// SPDX-License-Identifier: GPL-2.0-only
/* One-shot read of the SM-T515 USB-C controller and interface PMIC. */
#include <linux/delay.h>
#include <linux/i2c.h>
#include <linux/module.h>
#include <linux/of.h>
#include <linux/unaligned.h>

static int read_registers(struct i2c_adapter *bus, u16 address,
			  u8 *pointer, u16 pointer_size, u8 *value, u16 size)
{
	struct i2c_msg messages[] = {
		{ .addr = address, .len = pointer_size, .buf = pointer },
		{ .addr = address, .flags = I2C_M_RD, .len = size, .buf = value },
	};
	int ret;

	ret = i2c_transfer(bus, messages, ARRAY_SIZE(messages));
	return ret == ARRAY_SIZE(messages) ? 0 : ret < 0 ? ret : -EIO;
}

static int read_pmic(struct i2c_adapter *bus)
{
	u8 pointer = 0x73;
	u8 revision;
	int ret;

	ret = read_registers(bus, 0x3d, &pointer, 1, &revision, 1);
	if (!ret)
		pr_info("t515-otg-probe: S2MU005 revision register=%02x\n", revision);
	return ret;
}

static int read_typec(struct i2c_adapter *bus)
{
	u8 pointer[] = { 0, 0x08 };
	u8 version[4], state[4];
	int attempt, ret;

	/* The resident firmware can NAK while waking. */
	for (attempt = 0; attempt < 5; attempt++) {
		ret = read_registers(bus, 0x33, pointer, 2, version, sizeof(version));
		if (!ret)
			break;
		usleep_range(1000, 2000);
	}
	if (ret)
		return ret;
	if (!get_unaligned_le32(version) || get_unaligned_le32(version) == U32_MAX)
		return -ENODEV;

	pointer[1] = 0x20;
	ret = read_registers(bus, 0x33, pointer, 2, state, sizeof(state));
	if (!ret)
		pr_info("t515-otg-probe: S2MM005 firmware=%4ph state=%08x\n",
			version, get_unaligned_le32(state));
	return ret;
}

static int probe_bus(const char *path, u16 address, int (*read)(struct i2c_adapter *))
{
	struct device_node *node;
	struct i2c_adapter *bus;
	struct i2c_client *client;
	int ret;

	node = of_find_node_by_path(path);
	if (!node)
		return -ENODEV;
	bus = i2c_get_adapter_by_fwnode(of_fwnode_handle(node));
	of_node_put(node);
	if (!bus)
		return -ENODEV;

	/* Reserve the address and fail if another client owns it. */
	client = i2c_new_dummy_device(bus, address);
	ret = PTR_ERR_OR_ZERO(client);
	if (!ret) {
		ret = read(bus);
		i2c_unregister_device(client);
	}
	i2c_put_adapter(bus);
	if (ret)
		pr_warn("t515-otg-probe: %s address %02x read failed: %d\n",
			path, address, ret);
	return ret;
}

static int __init t515_otg_probe_init(void)
{
	int pmic, typec;

	if (!of_machine_is_compatible("samsung,gta3xllte"))
		return -ENODEV;
	pmic = probe_bus("/soc@0/i2c@13840000", 0x3d, read_pmic);
	typec = probe_bus("/soc@0/i2c@13890000", 0x33, read_typec);
	return pmic ? pmic : typec;
}

static void __exit t515_otg_probe_exit(void)
{
}

module_init(t515_otg_probe_init);
module_exit(t515_otg_probe_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("SM-T515 one-shot USB-C and interface PMIC readout");

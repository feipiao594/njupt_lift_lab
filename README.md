# NJUPT_LIFT_LAB

南京邮电大学通信工程大四实验周:  [FPGA课程设计] 电梯控制系统设计

使用 openxc7 的纯开源方案：

## 设备信息

我们使用的板子是 EGO1，在 `Makefile` 里可以看见有用的一些信息

```yaml
FAMILY  = artix7
PART    = xc7a35tcsg324-1
# 这是 FPGA 的型号
CABLE = ft2232
# 根据板子的原理图，可以搜索到其使用的芯片涉及的 cable 为 ft2232
```

## 使用方法

首先要安装 nix 版本的 [openxc7](https://github.com/openXC7/toolchain-nix/)

```shell
nix develop github:openxc7/toolchain-nix
./program.sh
```
# 奶鼠滚奶利奥

用 Godot 4.5.1 制作的 3D 厨房探索游戏。奶鼠可以滚着自制夹心饼干踩琴键，也可以下饼干步行，去厨房工作台逐层搭配饼干和奶油。

## 在新设备继续开发

1. 运行 `git clone https://github.com/Kieray0w0/Naireo.git`。
2. 安装 Godot 4.5.1 标准版，在项目管理器中导入 `Naireo/CheeseRun/project.godot`。
3. 打开项目后按 **F6** 运行当前场景，或按 **F5** 启动游戏。也可以在仓库根目录运行 `godot --path CheeseRun`。

仓库包含可运行的模型、纹理、角色动作和钢琴音频。`CheeseTools` 保存模型生成、预览与回归检查脚本。重新制作模型时可使用 Blender 4.5.3。逐帧参考对照工具需另外提供本地参考素材。Windows 启动脚本会优先使用 `CheeseTools/Godot/` 下的便携版 Godot，也支持 PATH 中的 `godot`。

## 操作

| 按键 | 动作 |
| --- | --- |
| W / S、A / D | 前进 / 后退、转向 |
| Shift、空格 | 冲刺、最多三段跳。翻倒后按空格原地站起 |
| F | 下饼干，或在自己的饼干旁重新骑上 |
| T | 发射钩锁，长按调整落点 |
| 鼠标右键拖动、滚轮 | 环视、缩放 |
| P / B / G / R | 前往琴键 / 琴凳 / 工厂 / 返回厨房地面 |

从右上角「奶利奥工坊」点击「自制奶利奥」前往工作台，步行到桌边也可以按 **E** 开始制作。

## 回归检查

在仓库根目录运行 `godot --headless --path CheeseRun --fixed-fps 60 --script ../CheeseTools/mount_walk_check.gd` 可验证步行和上下饼干。界面与画面检查需要图形窗口。部分工坊测试会保存测试配方，建议使用单独的测试用户数据目录。

# M2 AI 输入、饮食和热量记录

## 入口和配置

- 「主页」可以把文字或听写整理成训练草稿，也可以点「记一餐」。在「记录」中打开今日饮食可选日期、逐餐查看和确认删除。
- 「自己」中的「AI 引擎设置」支持预设或自定义的 HTTPS Chat Completions 接口。文字和视觉模型分别配置。无视觉模型时可用文字，未配置服务仍能手工记录。
- [AIProvider](../ios/TrainLog/Services/AIProvider.swift) 定义训练整理、单模板生成、图片导入、周计划、餐食估算、文字问答。当前云端实现为 [OpenAICompatibleProvider](../ios/TrainLog/Services/OpenAICompatibleProvider.swift)，端侧 AI 暂为不可用的预留接口。
- Key 保存在 [Keychain](../ios/TrainLog/Services/KeychainService.swift)，按最终接口地址隔离。切换地址不会携带未保存的密钥。旧版通用 Key 需要重新填写，可单独清除。
- [发送前确认](../ios/TrainLog/Views/Components/AIRequestButton.swift)展示地址、模型、文本和选中的图片。用户确认后才请求。详细字段见[云端边界](design.md)。超时、服务拒绝、限流或格式错误均提示，用户决定是否重试。

## 草稿、确认与保存

| 场景 | 用户可调整的内容 | 记录 |
| --- | --- | --- |
| 训练随手记 | 训练时间、名称、动作、每组类型、重量、次数，允许未知重量和次数留空 | 确认后写入已完成的 `WorkoutSession`，保留原始描述。补记时间仅用于本机记录，不推测时长 |
| 模板与计划 | 动作、组别、休息时间及每组目标，周计划还可换日 | [M4](m4-spec.md) 规定计划校验和替换流程 |
| 饮食 | 时间、餐次、食物名称、份量、热量和可选营养素，支持增删食物 | 确认后生成 `MealEntry` 和按顺序排列的 `FoodItem`。删除本机记录需确认 |

1. [图片准备](../ios/TrainLog/Services/AIImagePreparation.swift)在本机按方向缩放，最长边 1600 像素，重编码为不超过 2,000,000 字节的 JPEG。照片或描述变更后需重新估算或明确继续核对旧结果。原图不随餐食保存。
2. [草稿校验](../ios/TrainLog/Services/AIDraftParser.swift)检查类型、必填字段、非空项目和数值范围。模型给出的不确定项单独提示。每项热量必填，蛋白质、碳水和脂肪可留空。原估算按 0.5、1、1.5、2 倍调整时，份量、热量和已知营养素同步换算。仅修改份量文字时需自行核对热量。
3. 照片或文字估算与手动填写独立保留当前页面上的草稿。保存其中一餐后关闭页面，另一份不入库。关闭有输入的记餐页需确认。
4. [RecordStore](../ios/TrainLog/Services/RecordStore.swift)检查保存条件。先提交本机记录，授权写入时再向苹果健康同步该餐的膳食能量。健康写入失败无需重复保存本机记录。

## 身体档案与目标

[BodyProfile](../ios/TrainLog/Models/MealModels.swift) 在本机保存性别、年龄、身高、体重、日常活动水平、目标及可选调整值。新用户先确认档案，成年人可看参考热量。减脂、减肥、维持、增肌的默认调整分别为 −350、−500、0、+300 千卡，手动设置会替代默认值。活动热量的取值和算例见[架构说明](design.md)。

[自动化测试](../ios/TrainLogTests)使用模拟请求和构造数据。真实服务商的图片识别、数据处理政策和费用需要在实际使用前核对。

# M2 AI 输入、饮食和热量记录

## 入口和配置

- 「主页」可以把文字或听写整理成训练草稿，也可以点「记一餐」。在「记录」中打开今日饮食可选日期、逐餐查看和确认删除。
- 从「自己 → AI 引擎与视觉模型」打开「AI 引擎设置」。云端支持预设或自定义的 HTTPS Chat Completions 接口。文字和视觉模型分别配置。无视觉模型时可用文字，未配置服务仍能手工记录。
- [AIProvider](../ios/TrainLog/Services/AIProvider.swift) 定义训练整理、单模板生成、图片导入、周计划、餐食估算、文字问答。当前云端实现为 [OpenAICompatibleProvider](../ios/TrainLog/Services/OpenAICompatibleProvider.swift)，[Apple 智能](../ios/TrainLog/Services/LocalAIProvider.swift)通过系统 Foundation Models 在手机上生成文字和结构化草稿，继续走同一套草稿校验。[Apple 中国的启用说明](https://support.apple.com/zh-cn/127035)列出了适用机型和 iOS 27.3 起的支持条件。「重新检查本机状态」读取[系统报告的模型和语言支持情况](https://developer.apple.com/documentation/foundationmodels/detecting-available-apple-foundation-models)。真正能否生成需点「测试本机文字」和「测试本机图片」分别确认。模型不可用时仍能手工记录。
- Key 保存在 [Keychain](../ios/TrainLog/Services/KeychainService.swift)，按最终接口地址隔离。切换地址不会携带未保存的密钥。旧版通用 Key 需要重新填写，可单独清除。
- 切到 Apple 智能不移除已保存的云端配置。文字使用系统模型。iOS 27 起，确认系统模型支持[图片输入](https://developer.apple.com/documentation/foundationmodels/analyzing-images-with-multimodal-prompting)后可在本机识别餐食和训练模板，使用同一份重编码的图片。模型不可用、缺少视觉能力或调用失败时，可主动选择单次云端，仍须在预览中核对地址、模型、内容并再次确认。失败不会触发云端重试。
- 「快速测试」按所选的本机或云端模式单独测试文字和图片。文字使用固定短句，图片测试使用应用绘制的 224 × 224 蓝色色块和颜色问题。每次点按只测试一个模型。判断响应格式与预期内容，区分已收到其他答案和调用失败。云端测试的请求超时为 15 秒，可能计费。测试不读取个人照片或健康、训练记录。可取消，改动输入后清空旧结果。
- 同一台手机体验两种引擎时，先在云端页核对地址、填写密钥与模型，点「测试文本模型」和「测试视觉模型」，需要保留配置时点「保存」。再切到本机分别测试文字和图片。本机模式不保存云端页尚未提交的改动。快速测试只核对一次简短回答，计划是否完整、食物是否识别正确还需在各自页面核对。
- 新预设参考[硅基流动模型列表](https://cloud.siliconflow.cn/open/models?types=chat)、[百炼视觉接口](https://help.aliyun.com/zh/model-studio/qwen-vl-compatible-with-openai)、[DeepSeek 图像理解](https://api-docs.deepseek.com/zh-cn/guides/vision/)。已填配置不自动替换，服务商模型与账号权限仍需实测。
- [发送前确认](../ios/TrainLog/Views/Components/AIRequestButton.swift)展示地址、模型、文本和选中的图片。用户确认后才请求。详细字段见[云端边界](design.md)。超时、服务拒绝、限流或格式错误均提示，用户决定是否重试。

## 草稿、确认与保存

| 场景 | 用户可调整的内容 | 记录 |
| --- | --- | --- |
| 训练随手记 | 训练时间、名称、动作、每组类型、重量、次数，允许未知重量和次数留空 | 确认后写入已完成的 `WorkoutSession`，保留原始描述。补记时间仅用于本机记录，不推测时长 |
| 模板与计划 | 动作、组别、休息时间及每组目标，周计划还可换日 | [M4](m4-spec.md) 规定计划校验和替换流程 |
| 饮食 | 时间、餐次、食物名称、份量、热量和可选营养素，支持增删食物 | 确认后生成 `MealEntry` 和按顺序排列的 `FoodItem`。删除本机记录需确认 |

1. [图片准备](../ios/TrainLog/Services/AIImagePreparation.swift)在本机按方向缩放，最长边 1600 像素，重编码为不超过 2,000,000 字节的 JPEG。照片或描述变更后需重新估算或明确继续核对旧结果。原图不随餐食保存。
2. [草稿校验](../ios/TrainLog/Services/AIDraftParser.swift)检查类型、必填字段、非空项目和数值范围。模型给出的不确定项单独提示。每项热量必填，蛋白质、碳水和脂肪可留空。原估算按 0.5、1、1.5、2 倍调整时，份量、热量和已知营养素同步换算。仅修改份量文字时需自行核对热量。
3. 在「记一餐」确认估算后可以取消等待。识别成功后显示估算热量、三大营养素、明细和模型提示。只有餐中每项食物都提供某个营养素时才显示该项合计，已知的零值显示为 `0 g`。可以在结果卡修改用餐时间或餐次，或进入明细调整份量后返回。照片或文字估算与手动填写独立保留当前页面上的草稿。保存其中一餐后关闭页面，另一份不入库。关闭有输入的记餐页需确认。
4. [RecordStore](../ios/TrainLog/Services/RecordStore.swift)检查保存条件。先提交本机记录，授权写入时再向苹果健康同步该餐的膳食能量。健康写入失败无需重复保存本机记录。

## 身体档案与目标

[BodyProfile](../ios/TrainLog/Models/MealModels.swift) 在本机保存性别、年龄、身高、体重、日常活动水平、目标及可选调整值。新用户先确认档案，成年人可看参考热量。减脂、减肥、维持、增肌的默认调整分别为 −350、−500、0、+300 千卡，手动设置会替代默认值。活动热量的取值和算例见[架构说明](design.md)。

[自动化测试](../ios/TrainLogTests/AIFlowTests.swift)使用构造数据检查两种引擎及云端请求。苹果系统模型的实际生成另测。模拟器先直接向系统请求固定短句，系统模型不可用或无法执行该对照请求时，用例会标为跳过。对照可执行后，Vigor 的调用失败或回答不匹配仍会报错。真机上的模型、云端服务商的识别结果和费用需实际核对。

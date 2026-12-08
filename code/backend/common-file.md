# onevue-common-file：文件存储抽象

- Maven 模块：onevue-common/onevue-common-file
- Backend main：964229da7c01119952fe0f4b7b44790997cbb01d
- 代表文件：FileStorageProvider.java blob df6a1852676690657b79cc6640ea909fc13400f5
- 状态：SOURCE_RECONCILED

## 功能范围

FileStorageProvider 统一定义：

- store(FilePart, storageKey)：响应式上传并返回存储 key、URL、大小和内容类型。
- load(storageKey)：读取 Resource。
- readRange(storageKey, position, length)：原生有界范围读取；默认 fail closed，不允许通过全量读取再 skip 模拟 Range。
- supportsRangeReads(storageKey)：声明 Provider 是否支持原生有界读取。
- delete(storageKey)：删除对象。
- copy(sourceKey, targetKey)：复制对象，供版本快照/回滚使用。

另含 UEditorStoragePlugin 和 FileDtos。

## 设计约束

- 文件元数据只持有 storageKey，不直接依赖本地文件系统路径。
- 不支持原生 range read 的 Provider 必须明确返回不支持，不能隐式读取整个大文件。
- 业务授权、文件分享和租户隔离由 onevue-file/业务服务负责；存储 Provider 只实现对象存储协议。
- 删除、复制和回滚需要与元数据生命周期保持一致，避免孤儿对象和错误覆盖。

## 验收

本地/对象存储 Provider、断点 Range、超大文件内存边界、复制一致性、删除幂等、内容类型、路径穿越、租户授权和失败补偿。当前集成验收 NOT_RUN。

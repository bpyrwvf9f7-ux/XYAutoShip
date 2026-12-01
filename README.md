# XYAutoShip — 闲鱼自动发货插件（独立开发）

从零开发的 iOS Theos tweak，**不依赖任何逆向私有符号**。核心思路是运行时自适应：
遍历当前界面的 view 层级，用可配置关键词识别「已付款待发货订单」「买家昵称」「聊天输入框」「发送按钮」，
配合悬浮菜单管理商品与卡密，定时任务自动发货。

## 功能

- 悬浮球 + 侧边菜单（仿闲鱼助手风格）：商品管理 / 卡密配置 / 订单记录 / 自动发货开关 / 设置 / 运行日志
- **刷新已上架商品**：在「我发布的 / 宝贝管理」页面点刷新，插件扫描当前界面商品卡片并入库；也可手动新增
- **每个子页面单独配置**：点某商品进入详情子页，独立维护自己的卡密池、发货模板、自动发货开关
- **后台自动发货**：定时轮询待发货订单，按 `（下单人昵称）您的卡密为（卡密）` 模板自动填入聊天框并发送
- 订单去重：同一订单号只发一次；发货失败自动归还卡密
- 全部数据落在 `/var/mobile/Documents/XYAutoShip/` 的 plist，卸载 App 数据前不会丢

## 目录结构

```
XYAutoShip/
├── Tweak.xm                 入口 hook + 通知注册
├── XYASModels.*             商品/卡密/订单模型（NSCoding）
├── XYASDataStore.*          本地持久化与 CRUD
├── XYASRuntimeProbe.*       运行时视图探测（不逆向）
├── XYASMenuWindow.*         悬浮菜单窗口
├── XYASProductsVC.*         商品管理页（刷新/新增/列表）
├── XYASCardConfigVC.*       商品子页（独立卡密池/模板/开关）
├── XYASConfigVC.*           设置页（开关/间隔/日志）
├── XYASDeliveryEngine.*     轮询调度 + 自动发货引擎
├── resources/probe_keywords.plist  关键词配置（适配用）
├── XYAutoShip.plist         注入 filter
├── control / Makefile       Theos 打包
```

## 编译安装

```bash
# 需要 Theos 环境（iPhone 上或远程 SDK 均可）
cd XYAutoShip
make package          # 生成 .deb
scp packages/*.deb root@设备:/tmp/
ssh root@设备 "dpkg -i /tmp/*.deb && killall -9 Runner"
```

重启闲鱼后，屏幕出现可拖动悬浮球，点开即主菜单。

## 使用流程

1. 打开闲鱼 → 进入「我的 → 我发布的 / 宝贝管理」
2. 点悬浮球 → **商品管理 → 刷新已上架商品**，商品入库
3. 点某个商品 → 进入**子页面**配置：导入卡密（一行一个）、设置该商品专属模板、打开自动发货
4. 悬浮球 → **设置**：打开「自动发货总开关」，设轮询间隔（默认 15 秒）
5. 新订单付款后，插件自动识别昵称、取该商品一张卡密、按模板发送；订单记录里可看到明细

## 适配说明（重要）

闲鱼版本 UI 会变，插件不写死任何私有类。若识别不到订单/输入框，改关键词即可：
- 用 Filza 编辑 `/var/mobile/Documents/XYAutoShip/probe_keywords.plist`（不存在就从插件包
  `resources/probe_keywords.plist` 拷一份过去），插件启动时会优先读这个外部文件
- 按当前版本 App 的实际文案调整 `pending_status`（待发货状态词）、`nick_markers`（昵称前缀）、
  `input_placeholders`（聊天输入框提示词）、`send_titles`（发送按钮文字）、`refresh_titles`
- 改完重启闲鱼生效；也可把 App 截图里的按钮文字直接加进对应数组
- 排障先看：悬浮球 → 订单记录 → 运行日志，里面记了每轮扫描到几个订单、卡在哪一步

## 设计取舍

- 只做运行时可见界面的探测与交互，不构造私有网络请求、不硬编码签名算法，因此版本升级后通常只需改关键词
- 自动发送走真实 UI 输入与点击（等同人工操作），失败会回滚卡密并记录原因

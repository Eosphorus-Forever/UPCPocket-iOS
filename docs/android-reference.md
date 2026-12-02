# Android 原版调查

调查基准为 Android `main` 的 `d17cfdf8d2c928619925f74af273cd45850a30a0`。共享层参考该版本的文档、课表认证及接口实现，按校方接口行为重新实现。原版和它所引用的 UPC-MCP 的协议来源与许可见上游记录。 [Android README](https://github.com/dlam12138/UPCPocket/blob/d17cfdf8d2c928619925f74af273cd45850a30a0/README.md) · [接口契约](https://github.com/dlam12138/UPCPocket/blob/d17cfdf8d2c928619925f74af273cd45850a30a0/API.md) · [架构](https://github.com/dlam12138/UPCPocket/blob/d17cfdf8d2c928619925f74af273cd45850a30a0/ARCHITECTURE.md) · [协议来源与许可](https://github.com/dlam12138/UPCPocket/blob/d17cfdf8d2c928619925f74af273cd45850a30a0/docs/third-party/UPC-MCP.md)

## 模块与数据所有权

| Android 功能 | 接口与数据 | iOS 首阶段状态 |
| --- | --- | --- |
| 基础设施 `account`、`account-api`、`upc-auth` | Android 保存一份加密账密，按账号代次协调业务会话及私有数据的清理。密码只交受控认证层。插件与宿主管理导航和生命周期。 | 课表使用临时 WebKit 会话。KMP 持有登录尝试、业务 Cookie、缓存和失效状态。 |
| 移动课表 `timetable` | CAS 交接到校园 App，读取学期索引、指定周日期和课程。已同步周离线保存，记录与账号及时间关联。 | 学期索引、按周同步、节次拆分、原始课节和离线缓存已实现。 |
| 空闲教室 `classroom` | 公开查询按校区、日期、教学楼和节次提交。`all` 是教室目录，`js` 是所选节次都空闲的教室集合。 | 两校区公开查询及表单、结果校验已实现。 |
| 成绩及教务 `grades`、`jwxt` | 移动成绩按学期查询并使用加密缓存。教务通过独立 SSO，先核对学籍页学号，再按需读取成绩、考试、学业进度、课表、选课、教室、学籍与通知。教务首版结果保存在内存。 | 待接入。 |
| 校园卡 `card` | 余额按受控本人学号查询。本人流水独立登录、分页并常驻内存。余额快照和月度汇总按账号缓存。微信充值保存加密待查订单，支付与查单有独立状态。 | 待接入。 |
| 宿舍电量 `power` | 唐岛湾按楼栋和寝室直查及保存快照，古镇口走学校页面。寝室偏好独立于学校账号。 | 待接入。 |
| 图书馆 `library` | libseat、超星 seat、seatengine 各有会话和本人核验，座位布局、时间窗、预约及取消协议各异。隐藏座位属于设备偏好。 | 待接入。 |
| 石光 `shiguang`、e站通 `service-portal` | 独立认证及只读个人数据，分别查询活动、学分学时或办事目录、本人事项。 | 待接入。 |
| 地图、通讯录、卓越楼、培养方案 | `campusmap`、`directory`、`floorplan`、`curriculum` 处理随包资源或学校公开页面。校园路网有独立数据许可。 | 待接入。 |
| 待办、日程、专注 `todo`、`focus` | Room 持有任务、截止时间、提醒 revision、个人日程和专注活动与历史。校区、外观、首页布局等使用 DataStore。 | 待接入。 |
| 宿主与 PWA | Android 宿主含系统组件、提醒、诊断及 APK 更新。现有 PWA 用 IndexedDB 原子保存 V3 学期导出的所有周，个人日程、待办及专注各有本地存储。 | SwiftUI 原型提供首页、课表、空闲教室和设置。WidgetKit、通知及 V3 导入待接入。 |

详见原版的业务链路、持久化和隐私说明。 [业务会话](https://github.com/dlam12138/UPCPocket/blob/d17cfdf8d2c928619925f74af273cd45850a30a0/docs/adr/002-account-generation-and-business-sessions.md) · [数据所有权](https://github.com/dlam12138/UPCPocket/blob/d17cfdf8d2c928619925f74af273cd45850a30a0/docs/adr/003-data-ownership-and-schema-compatibility.md) · [隐私说明](https://github.com/dlam12138/UPCPocket/blob/d17cfdf8d2c928619925f74af273cd45850a30a0/docs/PRIVACY.md) · [官方入口](https://github.com/dlam12138/UPCPocket/blob/d17cfdf8d2c928619925f74af273cd45850a30a0/docs/upc/%E5%AE%98%E6%96%B9%E5%85%A5%E5%8F%A3.md)

## 首阶段校方协议

| 操作 | 学校接口 | 主要输入与返回 |
| --- | --- | --- |
| 课表登录 | `cas.upc.edu.cn/cas/login` → `app.upc.edu.cn/a_upc/api/cas/login` → `/site/weekschedule/index` | `service` 绑定课表回调。校方处理密码、验证码和二次验证。KMP 仅采纳业务域 Cookie，以学期索引读取确认会话可用。 |
| 学期索引 | `GET /timetable/wap/default/get-index` | `d.termInfo` 提供学年标识、学期、开学日和周数，`d.params` 提供学校报告的学期与周次。 |
| 指定周课表 | `POST /timetable/wap/default/get-datatmp` | 表单字段 `year`、`term`、`week`、`type=2`。返回 `d.weekdays` 和 `d.classes`，分别决定日期和课程项目。课程节次取自 `lessArr`，非连续节次拆开展示。 |
| 空闲教室 | `POST /freeclass/wap/default/search-all` | 表单字段 `xq`、`date`、`lh`，每一节提交一个 `jc[]`。返回 `d.listLh`、`d.all`、`d.js`。 |

业务请求走学校 HTTPS。课表遇到校方登录跳转、登录表单或业务码 `10013` 时请求重新授权。学校课表索引没有可核对的学号，新会话成功时会替换上一次的缓存，避免把上一会话的课程归给本次登录。失败的按周查询保留旧快照，完整七天均无课程才表示该周已同步且无课。 [课表认证源码](https://github.com/dlam12138/UPCPocket/blob/d17cfdf8d2c928619925f74af273cd45850a30a0/core/upc-auth/src/main/kotlin/com/upcpocket/app/upcauth/UpcTimetableAuthenticator.kt) · [课表解析源码](https://github.com/dlam12138/UPCPocket/blob/d17cfdf8d2c928619925f74af273cd45850a30a0/feature/timetable/src/main/kotlin/com/upcpocket/app/timetable/TimetableProtocol.kt) · [空闲教室源码](https://github.com/dlam12138/UPCPocket/blob/d17cfdf8d2c928619925f74af273cd45850a30a0/feature/classroom/src/main/kotlin/com/upcpocket/app/data/classroom/FreeClassroomRepository.kt)

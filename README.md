# DataAgent Mini

> 用自然语言完成数据发现、分析、复核与文件交付的多智能体数据分析平台。

DataAgent Mini 把用户的自然语言问题转换为一条可验证的分析链路：**数据发现 → 只读 SQL 查询 → 计算与可视化 → 结果复核 → 文件交付**。模型负责选择分析步骤，应用负责身份、会话、执行状态和资源管理，业务数据权限由 Doris 最终裁决。

## 项目截图

以下为数据分析工作台界面截图。

| 主页 | 历史会话 |
| --- | --- |
| ![主页](主页.png) | ![历史会话](历史会话.png) |

| 执行任务 |
| --- |
| ![执行任务](执行任务.png) |

## 核心能力

- **对话式分析**：自然语言提问，流式返回思考、工具调用、子任务进度和最终回答
- **多智能体协作**：Planner 统筹，Explorer 发现数据，Analyst 分析制图，Reviewer 复核交付
- **元数据召回**：基于 PostgreSQL 目录、Elasticsearch 索引与向量模型的混合检索
- **受控 SQL 执行**：`sqlglot` 只读校验，按用户角色使用独立 Doris 查询账号，流式读取结果并写入 CSV
- **隔离沙箱**：Docker 按用户/会话隔离工作区，默认禁网，只读挂载 Analyst 技能，支持空闲回收与文件恢复
- **运行控制**：后台 Run、SSE 订阅与重连、停止、断点恢复、会话标题生成和过期资源清理
- **文件交付**：Agent 通过 `[[DATAAGENT_ARTIFACT:<absolute_path>]]` 标记交付文件，前端展示附件并可下载
- **分析与评测**：内置示例数据生成、用户/角色初始化脚本和元数据全量/增量导入脚本

## 系统架构

```text
浏览器（React / Vite）
        │  HTTP + SSE
        ▼
FastAPI（单进程）
  ├── identity  用户选择、Doris 查询身份与加密凭据
  ├── metadata  业务目录、ES 索引、增量水位、语义召回
  ├── query     SQL 只读校验、Doris 执行、CSV 写入
  ├── assistant 会话、Run、Planner/Explorer/Analyst/Reviewer、SSE
  └── sandbox   Docker 工作区、文件与命令、租约和回收
        │
        ├── PostgreSQL  用户、凭据、元数据、会话、LangGraph Checkpoint
        ├── Doris       业务数据与实际权限
        ├── Elasticsearch + 向量服务  元数据检索
        ├── Redis       导入锁、沙箱租约与协调
        └── Docker      分析容器与持久数据卷
```

模型请求和 Doris 查询由应用进程发起，分析代码在禁网沙箱中运行；业务查询通过受控工具完成，查询结果写入会话工作区供其他 Agent 使用。

## 技术栈

| 层次 | 技术 |
| --- | --- |
| 后端 | Python 3.13、FastAPI、Uvicorn |
| Agent | LangChain 1.x、LangGraph 1.x、deepagents |
| 数据访问 | SQLAlchemy async、psycopg、asyncmy、sqlglot |
| 存储与检索 | PostgreSQL 17、Apache Doris 4.x、Elasticsearch 8.x、Redis 8 |
| 模型服务 | DeepSeek（LangChain DeepSeek）、OpenAI-compatible 模型、SiliconFlow Embedding |
| 沙箱 | Docker SDK、Python 3 + Node 分析镜像 |
| 前端 | React 19、Vite、TypeScript、Tailwind CSS、Zustand、react-markdown |
| 工程化 | uv、pytest、ruff、pyright、Biome、Vitest |

## 目录结构

```text
dataagent-mini/
├── main.py                   # FastAPI 入口（端口 7000）
├── app/
│   ├── shared/               # 配置、客户端、ORM、错误、日志与 trace
│   ├── identity/             # 用户、角色、Doris 查询身份与加密凭据
│   ├── metadata/             # 业务目录、索引同步、语义召回
│   ├── query/                # SQL 守卫、执行器与 CSV 结果交付
│   ├── assistant/            # 会话、Run、Agent 图、SSE、附件与后台任务
│   ├── sandbox/              # Docker 沙箱、文件、命令、租约与回收
│   └── runtime.py            # 应用资源装配与释放
├── resources/assistant/      # Planner/Explorer/Analyst/Reviewer 提示词与技能
├── conf/                     # app_config.yaml、meta_config.yaml、.env 模板
├── docker/                   # docker compose、PostgreSQL/ES/沙箱初始化文件
├── dbmock/                   # Git 子模块： Doris 示例数据生成
├── scripts/                  # 初始化数据库、用户、元数据导入、trace 工具
├── docs/                     # 架构与各模块开发文档
├── web/                      # React 前端
└── tests/                    # 后端测试
```

## 快速开始

### 0. 环境要求

- Python >= 3.13 与 [uv](https://docs.astral.sh/uv/)
- Node.js 20+ 与 npm
- Docker 与 Docker Compose
- 建议 Ubuntu Linux；Windows 建议使用 WSL2 + Ubuntu
- 同时运行应用、PostgreSQL、Elasticsearch、Redis、Doris 和一个分析沙箱时，建议至少 **24 GB 内存**

### 1. 安装依赖

```bash
uv sync
npm --prefix web ci
```

### 2. 配置

#### 后端环境变量

```bash
cp conf/.env.example conf/.env
```

编辑 `conf/.env`：

| 变量 | 说明 |
| --- | --- |
| `POSTGRES_PASSWORD` | PostgreSQL 密码（身份、元数据和会话库共用） |
| `DORIS_ADMIN_PASSWORD` | Doris 平台管理账号密码，用于元数据读取与权限管理 |
| `DORIS_CREDENTIAL_ENCRYPTION_KEY` | Doris 查询身份凭据的 Fernet 加密密钥 |
| `DEEPSEEK_API_KEY` | DeepSeek 模型服务密钥 |
| `SILICONFLOW_API_KEY` | SiliconFlow 向量模型服务密钥 |

生成加密密钥：

```bash
uv run python -c 'from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())'
```

#### 模型与存储配置

`conf/app_config.yaml` 配置：

- `doris`、`auth_postgresql`、`meta_postgresql`、`langgraph_postgresql`：数据库地址与账号
- `elasticsearch`、`embedding`：向量检索与 Embedding 服务
- `lm_config`：语言模型、默认模型 `use` 以及各 Specialist 的模型选择
- `agent.specialists`：Explorer / Analyst / Reviewer 的模型
- `metadata`、`sandbox`：Redis 锁与 Docker 宿主

`elasticsearch.embedding_size` 必须与实际向量模型输出维度一致；更换向量模型后需重建相关 ES 索引。

`conf/meta_config.yaml` 定义业务目录：表、字段、指标、别名、水位列和取值索引开关。

#### 前端代理

```bash
cp web/.env.example web/.env
```

默认将 `/api` 代理到 `http://localhost:7000`，后端地址变化时修改 `VITE_APP_PROXY`。

### 3. 启动基础服务

```bash
docker compose -f docker/compose.yml up -d
```

该命令启动：

- PostgreSQL 17（首次创建数据卷时自动初始化 `auth`、`meta`、`langgraph`）
- Elasticsearch 8（含 IK 分词）
- Redis 8
- Doris FE / BE 与初始化任务
- 按需构建 `dataagent-sandbox:latest` 沙箱镜像

PostgreSQL 默认用户为 `choseitaku`，compose 中默认密码为 `123123`，请与 `conf/.env` 中的 `POSTGRES_PASSWORD` 保持一致。

### 4. 准备 Doris 示例数据

`dbmock` 是 Git 子模块，数据文件由 Git LFS 管理：

```bash
git lfs install
git submodule update --init
git -C dbmock lfs pull
```

生成示例数据：

```bash
cp dbmock/.env.example dbmock/.env
# dbmock/.env 中 DB_USER 已配置为 choseitaku，按需修改 DB_PASSWORD
cd dbmock
uv sync
uv run scripts/init_db.py
uv run main.py --start-month 2026-01 --end-month 2026-08
cd ..
```

> `dbmock/scripts/init_db.py` 会删除并重建 `DB_NAME` 指定的数据库，只能用于可重建的本地数据。

### 5. 初始化应用数据库与预定义用户

在项目根目录执行：

```bash
uv run -m scripts.init_db
uv run -m scripts.bootstrap_users
```

预定义用户：

| 用户 | Doris 角色 | 查询范围 |
| --- | --- | --- |
| `admin` | `dataagent_admin` | 业务库全部表 |
| `growth` | `dataagent_growth` | 增长运营相关 16 张表 |
| `supply_chain` | `dataagent_supply_chain` | 供应链相关 15 张表 |

所有角色使用独立查询账号和 `normal` 工作组，仅授予查询权限；查询密码加密保存在身份数据库中。脚本可重复执行；收回授权需在 Doris 中执行 `REVOKE`。

### 6. 导入元数据

```bash
# 全量导入：替换元数据目录并重建字段、指标、取值索引
uv run -m scripts.import_metadata --full

# 后续增量：按水位追加字段取值
uv run -m scripts.import_metadata --incremental
```

首次导入、修改目录定义或更换向量模型后执行全量导入。全量脚本会先校验 YAML、Doris 源表，再写入 PostgreSQL 目录并重建 Elasticsearch 索引。修改 `conf/meta_config.yaml` 后需重新全量导入。

### 7. 启动后端与前端

```bash
# 终端 1：后端
uv run main.py

# 终端 2：前端
npm --prefix web run dev
```

| 服务 | 地址 |
| --- | --- |
| 前端 | http://localhost:7001 |
| 后端 OpenAPI | http://localhost:7000/docs |

也可以使用 Makefile：

```bash
make start               # 同时启动前后端
make run                 # 仅启动后端
make web                 # 仅启动前端
make init-db
make bootstrap-users
make import-full
make import-incremental
```

## 使用流程

1. 前端选择预定义用户，例如 `admin`
2. 创建会话并输入分析问题
3. 后端创建 Run，Planner 根据需要委派 Explorer、Analyst、Reviewer
4. 页面通过 SSE 展示思考、工具调用、子任务状态和最终回答
5. 分析过程中可停止运行、断线重连或恢复中断回合
6. 最终回答中的交付文件显示为附件，可在页面预览或下载

当前通过 `X-User-ID` 请求头选择应用用户；它用于选择会话归属和查询身份，**本身不能证明操作者身份**，运行环境需要信任使用者。

## 多智能体设计

| Agent | 职责 | 可用能力 |
| --- | --- | --- |
| Planner | 理解目标、委派任务、汇总与交付 | task、shell、文件读取 |
| Explorer | 发现数据、说明口径、提取结果 | `recall_context`、`execute_sql`、shell、文件操作 |
| Analyst | 计算、可视化、制作报告 | shell、文件操作、Analyst 技能 |
| Reviewer | 复核数据、计算与交付物 | shell、文件操作 |

- Planner 使用 PostgreSQL Checkpointer 持久化图状态，支持恢复中断回合
- Explorer / Analyst / Reviewer 作为 `CompiledSubAgent` 注册，不独立持久化
- 所有 Agent 共享当前会话工作区，CSV 等中间产物可直接传递
- 角色提示词与技能位于 `resources/assistant/`，修改后需重启后端
- 元数据召回不按用户角色过滤；SQL 权限由 Doris 对应用户的查询账号判定

## 接口概览

| 方法 | 路径 | 说明 |
| --- | --- | --- |
| GET | `/api/v1/users` | 获取预定义用户列表 |
| POST | `/api/v1/chat/create` | 创建会话 |
| GET | `/api/v1/chat/ls` | 列出当前用户会话 |
| GET | `/api/v1/chat/ls/{conversation_id}` | 读取会话消息历史 |
| POST | `/api/v1/chat/stream` | 发送消息并订阅 SSE |
| GET | `/api/v1/chat/{conversation_id}/run` | 查询当前运行状态 |
| GET | `/api/v1/chat/{conversation_id}/events` | 订阅已有运行 |
| POST | `/api/v1/chat/{conversation_id}/stop` | 停止当前运行 |
| POST | `/api/v1/chat/{conversation_id}/resume` | 恢复中断回合 |
| POST | `/api/v1/chat/delete` | 删除会话 |
| GET | `/api/v1/chat/attachment/get` | 下载会话附件 |

完整请求/响应模型以运行中的 `/docs` 为准。

## 开发与测试

```bash
# 后端测试
uv run pytest -q

# 前端测试
npm --prefix web test

# 后端静态检查
uv run ruff check
uv run pyright

# 前端构建与 API 契约检查
npm --prefix web run build
npm --prefix web run contract:check
```

API 类型由后端 OpenAPI 生成：

```bash
npm --prefix web run contract:generate
```

开发文档：

- [00_架构](docs/00_架构.md)
- [01_公共模块](docs/01_公共模块.md)
- [02_身份](docs/02_身份.md)
- [03_元数据](docs/03_元数据.md)
- [04_查询](docs/04_查询.md)
- [05_多智能体](docs/05_多智能体.md)
- [06_沙箱](docs/06_沙箱.md)

开发约定见 [AGENTS.md](AGENTS.md)。

## 注意事项

- Web 应用按**单进程**设计：Run 注册表、取消入口和 SSE 事件缓冲都在进程内，不要直接增加多个 Web worker
- 沙箱默认禁网；需要外部网络的分析应通过应用工具或模型完成
- 元数据目录与索引不按用户角色过滤，召回结果不代表数据读取权限
- 会话删除、资源清理、标题生成由后台异步任务执行，进程退出时会取消；未完成清理依赖删除标记在下一次扫描时补偿
- `.env`、数据库密码和模型密钥不要提交到 Git
- 本地 Docker 数据卷如果已经初始化，修改数据库账号后需重建数据卷或手动创建对应用户；远程数据库也需要存在同名账号

## 相关链接

- 完整版项目：https://github.com/2739673455/dataagent
- 示例数据子模块：https://github.com/2739673455/dbmock

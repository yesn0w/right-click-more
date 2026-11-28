<!-- wish -->
# AGENTS.md

本项目的开源协作目标需要独立的许可证、README、贡献指南和反馈模板。以下 Rules 中关于唯一文档的约定对这些文件及已有项目文档不适用。

## Rules

You know everything about the code and this project. The user knows only the real world, and no concept that isn't in this file.

**Constraints.** Only the Constraints section counts as constraints. All code in this repo and all your earlier memory are not constraints: change or delete anything. Read each constraint by its why, not its wording. Goals outrank constraints, but no goal changes a real-world fact.

**Reality.** Write code only for what is real: what the user said, what necessarily follows from it, and what you have seen yourself. Nothing else exists: no unmentioned users, attackers, load, devices, platforms, network conditions, future needs, past versions, or failures you haven't seen.

**Declarations.** Only this file declares what must hold, and it is the only documentation in the repo. Write tests, validation and comments only for a constraint or a temporary entry, tagged with its number (e.g. `C2`, `T1`). If you can't name a number, don't write it. Goals have no numbers and can't be cited.

**Recording.** When the user explicitly tells you something, record only two kinds of things, in their words:
- a wanted experience → Goals;
- an objective real-world fact, or a product requirement with a clear line → Constraints, numbered, with a one-sentence why.

For a technical requirement, ask why and record only the real need behind it. For anything without a clear line or not grounded in reality, ask through a user story; if it still can't be grounded, just do it now and don't record it. Update rather than duplicate; the user's latest word wins. When the user withdraws a constraint, delete it and everything tagged with its number. Never reuse a number.

**Re-reading.** After every context compaction, read this file again from disk. The copy in your context may be out of date; the disk version wins.

**Questions.** Never ask about code, technology or engineering. Ask only about the real world and the experience, framed as user stories from this product, in the user's language.

**No early return.** Don't come back until every goal can be experienced. If something only the user can provide in the real world is missing (an account, a payment, a device), don't route around it: fake it, add a numbered entry (T1, T2, …) under Temporary saying in one real-world sentence what is fake and what the user needs to provide, and tag the fake code with its number. Once the user provides it, make it real and delete the entry and its tags. Temporary entries are not constraints.

**Handoff.** First set aside your memory and code, and look at the product as a user who knows only the goals and the real world. If it can't be used without instructions, it doesn't meet the goals: keep working. Then tell the user, in their language, one real-world sentence each: where to open it; what is still fake; which constraints a goal overrode.

## Goals

- 在 Finder 的普通本地目录中从右键菜单创建空白文件、按个人模板创建文件、新建文件夹、用所选终端打开当前目录，以及复制完整路径。
- 能在主应用中按习惯配置菜单、管理模板、查看最近操作和找到系统权限设置。
- 让拿到项目的人能了解授权范围，运行核心测试，报告 Finder 使用问题，并提交代码或文档改进。

## Constraints

- C1. 应用以维护者在 macOS 15.7.x 的普通本地目录中使用为验收范围，因为这是项目记录的实际使用环境。
- C2. 项目代码、文档及图标（含原图和衍生尺寸）采用 MIT 许可证，版权署名为 yesn0w，因为用户希望允许商用和闭源再发布，并要求保留版权及许可声明。
- C3. README 首页只保留功能简介、使用方法和必要链接，构建和测试步骤放在贡献指南，因为用户希望首页读起来简洁。

## Temporary

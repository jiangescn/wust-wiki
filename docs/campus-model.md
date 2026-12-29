# 黄家湖三维校园模型维护说明

三维校园页面路由为 `/campus/map`，正文位于 `content/1.campus/9.map.md`。页面打开时默认只展示首屏海报，用户点击「加载全校园」后才按需引入 Three.js 与三维分块资源，不影响站内其他文章的加载体积。

## 核心文件与默认配置

| 模块 | 路径 | 说明 |
| --- | --- | --- |
| 页面正文与版权声明 | `content/1.campus/9.map.md` | 调用 `::campus-explorer` 并通过 `meta-copyright` 插槽展示原创模型版权声明 |
| 外壳与首屏海报 | `app/components/content/CampusExplorer.vue` | 加载前占位、重试入口与客户端组件挂载 |
| Three.js 场景与调度 | `app/components/CampusScene.client.vue` | 鸟瞰轮廓预载、6 并发分块下载、串行解析、相机控制与离页 GPU 资源释放 |
| 清单解析工具 | `app/utils/campus-model.ts` | 解析远端 `manifest.json` / `latest.json` 或回退本地单栋模型 |
| 本地回退资源 | `public/models/campus/teach1.glb`、`public/images/campus/teach1.png` | 教一楼单栋模型（5.64 MiB）与首屏静态海报 |

`nuxt.config.ts` 默认将 `NUXT_PUBLIC_CAMPUS_MANIFEST_URL` 指向公开 R2 资源清单：
`https://models.wust.club/campus/r091-m4-meshopt-f144ace0f59c/manifest.json`
如需在本地回退查看单栋教一楼模型，可在构建前将 `NUXT_PUBLIC_CAMPUS_MANIFEST_URL` 设为空字符串。

## 加载调度与渲染策略

1. **鸟瞰优先 + 六并发高清替换（2026-12-17）**：
   - 清单支持可选的 `overview` 鸟瞰模型（根节点包含 `part_0` 至 `part_99` 共 100 个简化网格，与 `parts` 数组下标一一对应）。
   - 点击加载后先请求鸟瞰轮廓，首帧绘出后即可自由旋转缩放（若鸟瞰缺失、解析失败或超过 12 秒未下完，自动跳过并直接加载高清分块）。
   - 随后启动最多 **6 个并发下载任务**拉取高清分块，进入单队列串行解析。每解析完一块即隐藏对应编号的鸟瞰网格，保持当前相机视角不变，全部替换完成后释放鸟瞰资源。
2. **按需重绘与内存回收**：
   - 仅在相机交互、分块更新、窗口缩放或重置视角时请求动画帧，画面静止时不空转刷新。渲染像素比上限设为 `1.5`。
   - 离开页面、重试或 WebGL 上下文丢失时立即中止在途请求并销毁几何体、材质与纹理。
3. **对数深度缓冲防闪烁**：
   - 整校场景跨度大，且湖面（如 `part-066` 高度约 `0.05`）与底层地面（高度 `0`）间距极近，普通 24 位透视深度缓冲在远景会产生严重 Z-fighting 闪烁。
   - 渲染器启用 `logarithmicDepthBuffer: true`，在不改动源模型坐标的前提下消除远景湖面重影，同时保留近景观察精度。

## Meshopt 压缩与本地构建预览

当前线上 `r091-m4-meshopt` 版本基于 `r091` 材质修订 4 的 100 个分块构建：
- **压缩配置**：使用 `gltfpack@1.3.0` 开启 `EXT_meshopt_compression`（位置与 UV 16 位量化、法线 12 位量化，不减面）。若单个分块出现精度告警或三角形/贴图哈希不一致，则自动回退关闭量化或保留原 GLB。100 块中有 90 块启用 Meshopt、10 块保留原 GLB。
- **体积对比**：高清分块 gzip 合计 `285,894,619` 字节（约 272.65 MiB，共 `41,668,600` 个三角形），鸟瞰模型 `1,836,283` 字节（`763,034` 个三角形），总传输体积较压缩前的 `646,963,875` 字节减少 **55.53%**。

在本地从原始分块生成压缩包并启动隔离预览的步骤（临时工具装在 `.cache/`，不写入项目生产依赖）：

```powershell
$src = '.cache/campus-source'
$out = 'artifacts/campus-m4-preview'
npm install --prefix $src --ignore-scripts --no-audit --no-fund gltfpack@1.3.0
python -m pip install --target "$src/pydeps" numpy==2.5.5 Pillow==13.0.0
$env:PYTHONPATH = "$src/pydeps"
$cli = "$src/node_modules/gltfpack/cli.js"

python scripts/pack_campus.py $src $out --cli $cli
python scripts/campus_overview.py $src $out $cli
node scripts/check-campus.mjs $out
node scripts/serve-campus.mjs $out
```

另开一个终端启动指向本地模型服务的 Wiki 预览：

```powershell
$env:NUXT_PUBLIC_CAMPUS_MANIFEST_URL = 'http://127.0.0.1:4195/latest.json'
node scripts/dev-preview.mjs --port 4194
```

打开 `http://127.0.0.1:4194/campus/map` 即可联调。自动化模拟回归可运行 `node scripts/qa-campus.cjs`（需本地 Playwright + Edge）。

## Cloudflare R2 发布与回退

- **存储与缓存策略**：模型托管在 Cloudflare R2 的 `wust-models` 桶，绑定域名 `https://models.wust.club`（关闭公共 `r2.dev`）。CORS 仅放行正式站与本地调试端口的 `GET`、`HEAD`。带版本号与哈希的不可变目录（如 `/campus/r091-m4-meshopt-f144ace0f59c/`）配置一年长期缓存，固定入口 `/campus/latest.json` 配置绕过缓存。
- **发布与回退**：新版本先全量上传分块并从远端读回校验 SHA-256，全部无误后再写入同目录 `manifest.json` 或更新 `latest.json`（模型对象均带 `Content-Encoding: gzip` 与 `Content-Type: model/gltf-binary`）。旧版本目录保留不删，如需紧急回退，将 `NUXT_PUBLIC_CAMPUS_MANIFEST_URL` 指回上一版清单，重新生成并部署静态站。只有使用[浮动入口](https://models.wust.club/campus/latest.json)的客户端才随该入口切换，修改它不会改变站点默认的固定版本。

## 建模源版本演进备查

- **教一单栋试点（2026-11-07）**：源自独立建模工程 `model/buildings/jiao1/working.blend`（SHA-256：`dc6902c4c6a09f6685b2332f995505999f4ea690f16e9b1e368af2f2bf7b3130`），导出 `teach1.glb` 共 `108,382` 个三角形、287 个网格。楼体 4 处文字标牌尚未从源工程提取。
- **整校 r091 材质修复（2026-11-16）**：`m2` 版本在 36 个分块中烘焙了 129 项程序化底色与法线贴图（教三 4096 图集、其余 2048 图集），解决初版砖墙发白问题。`m4` 版本修复了分块 62、63（教十二/教十三）细墙面因图集采样不足 1 像素导致的黑条问题，改为烘焙可重复砖纹单元并保留重复 UV。

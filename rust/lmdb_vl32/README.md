# breeze-lmdb

Breeze 旧 ObjectBox（`breeze_db/data.mdb`）导入专用的最小 LMDB FFI。

## 为什么不用 `lmdb` / `lmdb-sys` 0.8

- `lmdb-sys 0.8.0` vendor 的是 LMDB 0.9.21，源码里没有 `MDB_VL32`；
- LMDB 0.9.x 的 release tag（核对到 0.9.36）都没有 `MDB_VL32`；
- LMDB 1.0.x 的磁盘格式版本是 3，而 ObjectBox 写的是版本 1，1.0.x 会以
  `MDB_VERSION_MISMATCH` 拒绝。

## vendor 的版本

- 来源：`LMDB/lmdb` 的 `mdb.master` 分支，commit 见 `vendor/COMMIT`
  （0.9.70 开发线）；
- 32 位 target 编译时定义 `MDB_VL32`，让 32 位进程读取 64 位页号的
  ObjectBox 数据库；64 位 target 不定义，走标准布局；
- `MDB_DATA_VERSION` 仍是 1，与 ObjectBox 兼容；
- 许可证见 `vendor/COPYRIGHT` 和各源文件头部。

## 验证

64 位主机：

```bash
cargo test
```

32 位实测（Windows i686，走 `MDB_VL32`，读真实 64 位布局库）：

```bash
BREEZE_LMDB_TEST_DB=path/to/breeze_db \
  cargo test --target i686-pc-windows-msvc -- --ignored --nocapture
```

真实样本应读出 35 条，与 64 位 LMDB 的结果一致。

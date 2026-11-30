//! Minimal FFI wrapper around LMDB 0.9.70 for Breeze's legacy ObjectBox import.
//!
//! The vendored C source is built with `MDB_VL32` on 32-bit targets. ObjectBox
//! writes 64-bit page numbers even from 32-bit Android builds, and `MDB_VL32`
//! is LMDB's official mode for a 32-bit process to read such a database.
//!
//! Only the handful of operations needed by `db::obx_reader` are exposed:
//! open/close, read transactions, cursors, and (for tests) writes.

#![allow(non_camel_case_types)]

use std::ffi::{CStr, CString, c_char, c_int, c_uint, c_void};
use std::fmt;
use std::marker::PhantomData;
use std::path::Path;
use std::ptr;
use std::slice;

/// `mdb_size_t`, used by `mdb_env_set_mapsize`. It is `uint64_t` under
/// `MDB_VL32` and `size_t` otherwise; both are 64 bit for our targets.
pub type MdbSize = u64;

/// `MDB_val.mv_size` is plain `size_t`, not `mdb_size_t`: 32 bit on 32-bit
/// targets even when the C library is built with `MDB_VL32`.
#[cfg(target_pointer_width = "32")]
pub type MdbValLen = u32;
#[cfg(target_pointer_width = "64")]
pub type MdbValLen = usize;

#[cfg(target_os = "windows")]
pub type MdbMode = c_int;
#[cfg(any(target_os = "macos", target_os = "ios"))]
pub type MdbMode = u16;
#[cfg(all(unix, not(any(target_os = "macos", target_os = "ios"))))]
pub type MdbMode = c_uint;

#[repr(C)]
pub struct MDB_env {
    _private: [u8; 0],
}

#[repr(C)]
pub struct MDB_txn {
    _private: [u8; 0],
}

#[repr(C)]
pub struct MDB_cursor {
    _private: [u8; 0],
}

#[repr(C)]
#[derive(Debug, Clone, Copy)]
pub struct MDB_val {
    pub mv_size: MdbValLen,
    pub mv_data: *mut c_void,
}

const MDB_RDONLY: c_uint = 0x20000;
const MDB_NOLOCK: c_uint = 0x400000;
const MDB_NOTFOUND: c_int = -30798;
const MDB_FIRST: c_int = 0;
const MDB_NEXT: c_int = 8;
const MDB_SET_RANGE: c_int = 17;
const EINVAL: c_int = 22;

#[cfg(target_pointer_width = "32")]
unsafe extern "C" {
    // lmdb.h renames the entry point under MDB_VL32 to prevent mixing builds.
    fn mdb_env_create_vl32(env: *mut *mut MDB_env) -> c_int;
}

#[cfg(target_pointer_width = "64")]
unsafe extern "C" {
    fn mdb_env_create(env: *mut *mut MDB_env) -> c_int;
}

unsafe extern "C" {
    fn mdb_env_set_mapsize(env: *mut MDB_env, size: MdbSize) -> c_int;
    fn mdb_env_open(env: *mut MDB_env, path: *const c_char, flags: c_uint, mode: MdbMode) -> c_int;
    fn mdb_env_close(env: *mut MDB_env);
    fn mdb_txn_begin(
        env: *mut MDB_env,
        parent: *mut MDB_txn,
        flags: c_uint,
        txn: *mut *mut MDB_txn,
    ) -> c_int;
    fn mdb_txn_commit(txn: *mut MDB_txn) -> c_int;
    fn mdb_txn_abort(txn: *mut MDB_txn);
    fn mdb_dbi_open(
        txn: *mut MDB_txn,
        name: *const c_char,
        flags: c_uint,
        dbi: *mut c_uint,
    ) -> c_int;
    fn mdb_cursor_open(txn: *mut MDB_txn, dbi: c_uint, cursor: *mut *mut MDB_cursor) -> c_int;
    fn mdb_cursor_get(
        cursor: *mut MDB_cursor,
        key: *mut MDB_val,
        data: *mut MDB_val,
        op: c_int,
    ) -> c_int;
    fn mdb_cursor_close(cursor: *mut MDB_cursor);
    fn mdb_put(
        txn: *mut MDB_txn,
        dbi: c_uint,
        key: *mut MDB_val,
        data: *mut MDB_val,
        flags: c_uint,
    ) -> c_int;
    fn mdb_strerror(rc: c_int) -> *const c_char;
}

#[cfg(target_pointer_width = "32")]
unsafe fn env_create(out: *mut *mut MDB_env) -> c_int {
    unsafe { mdb_env_create_vl32(out) }
}

#[cfg(target_pointer_width = "64")]
unsafe fn env_create(out: *mut *mut MDB_env) -> c_int {
    unsafe { mdb_env_create(out) }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Error {
    code: c_int,
}

impl Error {
    pub fn code(self) -> c_int {
        self.code
    }

    fn new(code: c_int) -> Self {
        Self { code }
    }
}

impl fmt::Display for Error {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        // mdb_strerror handles both MDB_* (negative) and errno (positive) codes.
        let message = unsafe { CStr::from_ptr(mdb_strerror(self.code)) }.to_string_lossy();
        write!(f, "{message} ({})", self.code)
    }
}

impl std::error::Error for Error {}

fn check(rc: c_int) -> Result<(), Error> {
    if rc == 0 { Ok(()) } else { Err(Error::new(rc)) }
}

fn empty_val() -> MDB_val {
    MDB_val {
        mv_size: 0,
        mv_data: ptr::null_mut(),
    }
}

fn make_val(bytes: &[u8]) -> Result<MDB_val, Error> {
    if bytes.len() > MdbValLen::MAX as usize {
        return Err(Error::new(EINVAL));
    }
    Ok(MDB_val {
        mv_size: bytes.len() as MdbValLen,
        mv_data: if bytes.is_empty() {
            ptr::null_mut()
        } else {
            bytes.as_ptr() as *mut c_void
        },
    })
}

fn copy_val(val: MDB_val) -> Vec<u8> {
    if val.mv_size == 0 {
        return Vec::new();
    }
    // LMDB guarantees the pointer is valid until the next cursor operation.
    unsafe { slice::from_raw_parts(val.mv_data as *const u8, val.mv_size as usize).to_vec() }
}

/// An LMDB environment. Dropping it closes the environment.
pub struct Env {
    ptr: *mut MDB_env,
}

impl Env {
    fn open(path: &Path, map_size: MdbSize, flags: c_uint) -> Result<Self, Error> {
        let path = path.to_str().ok_or(Error::new(EINVAL))?;
        let c_path = CString::new(path).map_err(|_| Error::new(EINVAL))?;

        let mut raw = ptr::null_mut();
        unsafe { check(env_create(&mut raw))? };
        let env = Self { ptr: raw };
        unsafe {
            check(mdb_env_set_mapsize(env.ptr, map_size))?;
            check(mdb_env_open(
                env.ptr,
                c_path.as_ptr(),
                flags,
                0o664 as MdbMode,
            ))?;
        }
        Ok(env)
    }

    /// Read-only open. `MDB_NOLOCK` matches the previous lmdb 0.8 setup and
    /// avoids creating a lock file next to the legacy data.
    pub fn open_ro(path: &Path, map_size: MdbSize) -> Result<Self, Error> {
        Self::open(path, map_size, MDB_RDONLY | MDB_NOLOCK)
    }

    /// Read-write open, used by tests that seed a synthetic database.
    pub fn open_rw(path: &Path, map_size: MdbSize) -> Result<Self, Error> {
        Self::open(path, map_size, 0)
    }

    pub fn begin_ro(&self) -> Result<Txn<'_>, Error> {
        self.begin(MDB_RDONLY)
    }

    pub fn begin_rw(&self) -> Result<Txn<'_>, Error> {
        self.begin(0)
    }

    fn begin(&self, flags: c_uint) -> Result<Txn<'_>, Error> {
        let mut raw = ptr::null_mut();
        unsafe { check(mdb_txn_begin(self.ptr, ptr::null_mut(), flags, &mut raw))? };
        Ok(Txn {
            ptr: raw,
            done: false,
            _env: PhantomData,
        })
    }
}

impl Drop for Env {
    fn drop(&mut self) {
        unsafe { mdb_env_close(self.ptr) };
    }
}

/// A transaction borrowing its environment. Dropping an uncommitted
/// transaction aborts it.
pub struct Txn<'env> {
    ptr: *mut MDB_txn,
    done: bool,
    _env: PhantomData<&'env Env>,
}

impl Txn<'_> {
    /// Open the unnamed/main database (ObjectBox stores all entities there).
    pub fn main_db(&self) -> Result<u32, Error> {
        let mut dbi = 0;
        unsafe { check(mdb_dbi_open(self.ptr, ptr::null(), 0, &mut dbi))? };
        Ok(dbi)
    }

    pub fn cursor(&self, dbi: u32) -> Result<Cursor<'_>, Error> {
        let mut raw = ptr::null_mut();
        unsafe { check(mdb_cursor_open(self.ptr, dbi, &mut raw))? };
        Ok(Cursor {
            ptr: raw,
            _txn: PhantomData,
        })
    }

    /// Insert or replace a record. Only valid in a read-write transaction.
    pub fn put(&mut self, dbi: u32, key: &[u8], value: &[u8]) -> Result<(), Error> {
        let mut key = make_val(key)?;
        let mut value = make_val(value)?;
        unsafe { check(mdb_put(self.ptr, dbi, &mut key, &mut value, 0)) }
    }

    pub fn commit(mut self) -> Result<(), Error> {
        // mdb_txn_commit frees the transaction even when it fails.
        let rc = unsafe { mdb_txn_commit(self.ptr) };
        self.done = true;
        check(rc)
    }
}

impl Drop for Txn<'_> {
    fn drop(&mut self) {
        if !self.done {
            unsafe { mdb_txn_abort(self.ptr) };
        }
    }
}

/// A cursor borrowing its transaction. Dropping it closes the cursor.
pub struct Cursor<'txn> {
    ptr: *mut MDB_cursor,
    _txn: PhantomData<&'txn Txn<'txn>>,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Entry {
    pub key: Vec<u8>,
    pub value: Vec<u8>,
}

impl Cursor<'_> {
    pub fn first(&mut self) -> Result<Option<Entry>, Error> {
        self.get_with_val(MDB_FIRST, empty_val())
    }

    pub fn next(&mut self) -> Result<Option<Entry>, Error> {
        self.get_with_val(MDB_NEXT, empty_val())
    }

    /// Position at the first key greater than or equal to `key`.
    pub fn set_range(&mut self, key: &[u8]) -> Result<Option<Entry>, Error> {
        let val = make_val(key)?;
        self.get_with_val(MDB_SET_RANGE, val)
    }

    fn get_with_val(&mut self, op: c_int, mut key: MDB_val) -> Result<Option<Entry>, Error> {
        let mut value = empty_val();
        let rc = unsafe { mdb_cursor_get(self.ptr, &mut key, &mut value, op) };
        if rc == MDB_NOTFOUND {
            return Ok(None);
        }
        check(rc)?;
        Ok(Some(Entry {
            key: copy_val(key),
            value: copy_val(value),
        }))
    }
}

impl Drop for Cursor<'_> {
    fn drop(&mut self) {
        unsafe { mdb_cursor_close(self.ptr) };
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn temp_dir(tag: &str) -> std::path::PathBuf {
        let stamp = std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .unwrap()
            .as_nanos();
        let dir =
            std::env::temp_dir().join(format!("breeze_lmdb_{tag}_{}_{stamp}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        dir
    }

    #[test]
    fn write_then_read_roundtrip() {
        let dir = temp_dir("roundtrip");
        {
            let env = Env::open_rw(&dir, 8 * 1024 * 1024).unwrap();
            let mut txn = env.begin_rw().unwrap();
            let db = txn.main_db().unwrap();
            txn.put(db, b"k1", b"v1").unwrap();
            txn.put(db, b"k2", b"v2").unwrap();
            txn.commit().unwrap();
        }

        let env = Env::open_ro(&dir, 8 * 1024 * 1024).unwrap();
        let txn = env.begin_ro().unwrap();
        let db = txn.main_db().unwrap();
        let mut cursor = txn.cursor(db).unwrap();
        let mut entries = Vec::new();
        let mut current = cursor.first().unwrap();
        while let Some(entry) = current {
            entries.push((entry.key, entry.value));
            current = cursor.next().unwrap();
        }
        assert_eq!(
            entries,
            vec![
                (b"k1".to_vec(), b"v1".to_vec()),
                (b"k2".to_vec(), b"v2".to_vec()),
            ]
        );

        drop(cursor);
        drop(txn);
        drop(env);
        std::fs::remove_dir_all(&dir).ok();
    }

    /// Reads a real ObjectBox `data.mdb` with the current target.
    ///
    /// Run the 32-bit verification with:
    /// `BREEZE_LMDB_TEST_DB=path/to/breeze_db cargo test --target i686-pc-windows-msvc -- --ignored --nocapture`
    #[test]
    #[ignore]
    fn reads_real_objectbox_db_from_env() {
        let dir = std::env::var("BREEZE_LMDB_TEST_DB")
            .expect("set BREEZE_LMDB_TEST_DB to the ObjectBox db directory");
        let env = Env::open_ro(Path::new(&dir), 64 * 1024 * 1024).unwrap();
        let txn = env.begin_ro().unwrap();
        let db = txn.main_db().unwrap();
        let mut cursor = txn.cursor(db).unwrap();

        let mut count = 0usize;
        let mut bytes = 0usize;
        let mut current = cursor.first().unwrap();
        while let Some(entry) = current {
            count += 1;
            bytes += entry.key.len() + entry.value.len();
            if count == 1 {
                println!(
                    "first key={:02x?} value_len={}",
                    entry.key,
                    entry.value.len()
                );
            }
            current = cursor.next().unwrap();
        }
        println!(
            "entries={count} bytes={bytes} pointer_width={}",
            std::mem::size_of::<usize>() * 8
        );
        assert!(count > 0, "no entries read from {dir}");
    }

    #[test]
    fn set_range_starts_at_first_ge_key() {
        let dir = temp_dir("range");
        {
            let env = Env::open_rw(&dir, 8 * 1024 * 1024).unwrap();
            let mut txn = env.begin_rw().unwrap();
            let db = txn.main_db().unwrap();
            for key in [&b"a"[..], &b"c"[..], &b"e"[..]] {
                txn.put(db, key, b"x").unwrap();
            }
            txn.commit().unwrap();
        }

        let env = Env::open_ro(&dir, 8 * 1024 * 1024).unwrap();
        let txn = env.begin_ro().unwrap();
        let db = txn.main_db().unwrap();
        let mut cursor = txn.cursor(db).unwrap();
        let entry = cursor.set_range(b"b").unwrap().unwrap();
        assert_eq!(entry.key, b"c");
        assert!(cursor.set_range(b"z").unwrap().is_none());

        drop(cursor);
        drop(txn);
        drop(env);
        std::fs::remove_dir_all(&dir).ok();
    }
}

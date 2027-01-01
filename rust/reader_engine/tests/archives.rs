use rossi_reader_engine::{BookHandle, ViewState};
use std::{fs::File, io::Write, path::Path};

const IMAGE: &[u8] = include_bytes!("../../wulfperl/tests/data/avif/420-limited-1.avif");
const OTHER: &[u8] = include_bytes!("../../wulfperl/tests/data/avif/444-full-1.avif");
fn verify(path: &Path, bytes: &[u8], page: usize) {
    let book = BookHandle::open(path).unwrap();
    let frame = book.render(ViewState::new(page, 8, 14)).unwrap();
    assert_eq!((frame.base.width, frame.base.height), (19, 35));
    assert_eq!(frame.base.rgba, wulfperl::decode_rgba(bytes).unwrap().rgba);
    assert!(frame.detail.is_none());
}

#[test]
fn solid_seven_reads_second_member() {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("solid.cb7");
    let mut writer = sevenz_rust2::ArchiveWriter::create(&path).unwrap();
    let entries = ["1.avif", "2.avif"].map(sevenz_rust2::ArchiveEntry::new_file);
    let readers = [OTHER, IMAGE].map(sevenz_rust2::SourceReader::new);
    writer
        .push_archive_entries(entries.to_vec(), Vec::from(readers))
        .unwrap();
    writer.finish().unwrap();
    verify(&path, IMAGE, 1);
}

#[test]
fn rar_and_tar_keep_original_pixels() {
    let dir = tempfile::tempdir().unwrap();
    let rar = dir.path().join("sample.rar");
    let mut builder = rars::Builder::new(rars::ArchiveVersion::Rar50).store(true);
    builder
        .add_bytes(b"1.avif".to_vec(), IMAGE.to_vec(), None, None)
        .unwrap();
    builder.write_to_path(&rar, None).unwrap();
    verify(&rar, IMAGE, 0);
    let path = dir.path().join("sample.tar");
    let mut tar = tar::Builder::new(File::create(&path).unwrap());
    let mut header = tar::Header::new_gnu();
    header.set_size(IMAGE.len() as u64);
    header.set_mode(0o644);
    tar.append_data(&mut header, "1.avif", IMAGE).unwrap();
    tar.finish().unwrap();
    verify(&path, IMAGE, 0);
}

#[test]
fn epub_uses_spine_order_over_names() {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("spine.epub");
    let mut z = zip::ZipWriter::new(File::create(&path).unwrap());
    for (name,bytes) in [
 ("mimetype",b"application/epub+zip".as_slice()),
 ("META-INF/container.xml",br#"<container><rootfiles><rootfile full-path="OPS/content.opf"/></rootfiles></container>"#),
 ("OPS/content.opf",br#"<package><manifest><item id="a" href="a.avif" media-type="image/avif"/><item id="b" href="b.avif" media-type="image/avif"/></manifest><spine><itemref idref="b"/><itemref idref="a"/></spine></package>"#),
 ("OPS/a.avif",OTHER),("OPS/b.avif",IMAGE)]{
 z.start_file(name,zip::write::SimpleFileOptions::default()).unwrap();
 z.write_all(bytes).unwrap();
 }
    z.finish().unwrap();
    verify(&path, IMAGE, 0);
    verify(&path, OTHER, 1);
}

#[test]
fn pdf_rasterizes_page_and_skips_speculative_render() {
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("book.pdf");
    let mut pdf = String::from("%PDF-1.4\n");
    let mut offsets = String::new();
    let stream = "1 0 0 rg 0 0 60 40 re f";
    let body = format!(
        "<< /Length {} >>\nstream\n{stream}\nendstream",
        stream.len()
    );
    let page = "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 60 40] /Contents 3 0 R >>";
    for (i, obj) in [
        "<< /Type /Catalog /Pages 2 0 R >>",
        "<< /Type /Pages /Kids [4 0 R 5 0 R] /Count 2 >>",
        &body,
        page,
        page,
    ]
    .iter()
    .enumerate()
    {
        offsets += &format!("{:010} 00000 n \n", pdf.len());
        pdf += &format!("{} 0 obj\n{obj}\nendobj\n", i + 1);
    }
    pdf += &format!(
        "xref\n0 6\n0000000000 65535 f \n{offsets}trailer\n<< /Size 6 /Root 1 0 R >>\nstartxref\n{}\n%%EOF\n",
        pdf.len()
    );
    std::fs::write(&path, pdf).unwrap();
    let book = BookHandle::open(path).unwrap();
    assert_eq!(book.page_count(), 2);
    let frame = book.render(ViewState::new(0, 60, 40)).unwrap();
    let center = (frame.base.width * (frame.base.height / 2) + frame.base.width / 2) as usize * 4;
    assert_eq!(&frame.base.rgba[center..center + 4], &[255, 0, 0, 255]);
    assert_eq!(book.cache_stats().encoded_bytes, 0);
}

#[test]
fn shared_index_opens_only_the_requested_member_and_preserves_source_identity() {
    use std::sync::Arc;
    use wulfperl::reader_source::ReaderSource;
    use zip::CompressionMethod::{Deflated, Stored};
    let dir = tempfile::tempdir().unwrap();
    let path = dir.path().join("mixed.cbz");
    let mut writer = zip::ZipWriter::new(File::create(&path).unwrap());
    for (name, method, bytes) in [
        ("a/1.avif", Stored, OTHER),
        ("a/10.avif", Stored, OTHER),
        ("a/2.avif", Deflated, IMAGE),
        ("b/2.avif", Stored, OTHER),
        ("__MACOSX/._2.avif", Stored, OTHER),
        ("note.txt", Stored, OTHER),
    ] {
        writer
            .start_file(
                name,
                zip::write::SimpleFileOptions::default().compression_method(method),
            )
            .unwrap();
        writer.write_all(bytes).unwrap();
    }
    writer.finish().unwrap();
    // A bad local header on the cover must not block resuming in the middle.
    File::options()
        .write(true)
        .open(&path)
        .unwrap()
        .write_all(b"bad!")
        .unwrap();
    let index = Arc::new(ReaderSource::open(&path).unwrap());
    assert_eq!(
        index.names().collect::<Vec<_>>(),
        ["a/1.avif", "a/2.avif", "a/10.avif", "b/2.avif"]
    );
    assert!(index.page_bytes(0).is_err());
    assert!(
        index
            .read_bounded(1, IMAGE.len() as u64 - 1)
            .unwrap()
            .is_none()
    );
    assert_eq!(
        index.read_bounded(1, IMAGE.len() as u64).unwrap().unwrap(),
        IMAGE
    );
    assert_eq!(index.page_bytes(3).unwrap(), OTHER);
    let book = BookHandle::from_index(index.clone(), Default::default()).unwrap();
    assert_eq!(book.page_name(3), Some("b/2.avif"));
    let frame = book.render(ViewState::new(1, 8, 14)).unwrap();
    assert_eq!(frame.base.rgba, wulfperl::decode_rgba(IMAGE).unwrap().rgba);
    std::thread::scope(|scope| {
        for (slot, expected) in [(1, IMAGE), (3, OTHER)] {
            let source = index.clone();
            scope.spawn(move || {
                for _ in 0..40 {
                    assert_eq!(source.page_bytes(slot).unwrap(), expected);
                }
            });
        }
    });
}

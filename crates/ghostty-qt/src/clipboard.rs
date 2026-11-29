#[cxx::bridge]
mod ffi {
    unsafe extern "C++" {
        include!("ghostty-qt/src/clipboard_helper.h");
        include!("cxx-qt-lib/qstring.h");
        type QString = cxx_qt_lib::QString;

        #[namespace = "ghostty_clipboard"]
        fn copy_image_file_to_clipboard(path: &QString) -> bool;
    }
}

pub fn copy_image_to_clipboard(path: &str) -> bool {
    let qpath = cxx_qt_lib::QString::from(path);
    ffi::copy_image_file_to_clipboard(&qpath)
}

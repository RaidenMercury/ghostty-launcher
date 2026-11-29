#include "clipboard_helper.h"

#include <QClipboard>
#include <QGuiApplication>
#include <QImage>
#include <QImageReader>
#include <QSize>

namespace ghostty_clipboard {
bool copy_image_file_to_clipboard(const QString& path) {
    QClipboard* cb = QGuiApplication::clipboard();
    if (!cb) {
        return false;
    }
    QImageReader reader(path);
    reader.setAutoTransform(true);
    const QSize sz = reader.size();
    if (sz.isValid() && (sz.width() > 4096 || sz.height() > 4096)) {
        reader.setScaledSize(sz.scaled(4096, 4096, Qt::KeepAspectRatio));
    }
    const QImage img = reader.read();
    if (img.isNull()) {
        return false;
    }
    cb->setImage(img);
    return true;
}
}

#include <qdiriterator.h>
#include <qfile.h>
#include <qfileinfo.h>
#include <qimagereader.h>
#include <qjsonarray.h>
#include <qjsondocument.h>
#include <qrandom.h>

#include <algorithm>

#include "commands.hpp"
#include "io.hpp"
#include "scheme.hpp"
#include "theme.hpp"

namespace sadaf {

using Qt::StringLiterals::operator""_s;

namespace {

bool isVideo(const QString& path) {
    static const QStringList k_videos{ u"mp4"_s, u"mkv"_s, u"webm"_s, u"mov"_s, u"avi"_s };
    return k_videos.contains(QFileInfo(path).suffix().toLower());
}

bool isWallpaper(const QString& path) {
    static const QStringList k_pictures{ u"jpg"_s, u"jpeg"_s, u"png"_s, u"webp"_s, u"tif"_s, u"tiff"_s, u"gif"_s };
    return QFileInfo(path).isFile() && (isVideo(path) || k_pictures.contains(QFileInfo(path).suffix().toLower()));
}

QSize sizeOf(const QString& path) {
    if (!isVideo(path))
        return QImageReader(path).size();
    try {
        const auto lines =
            output({ .command = { u"ffprobe"_s, u"-v"_s, u"error"_s, u"-select_streams"_s, u"v:0"_s, u"-show_entries"_s,
                         u"stream=width,height:stream_side_data=rotation"_s, u"-of"_s, u"default=nw=1:nk=1"_s, path },
                       .quiet = true })
                .split('\n');
        const QSize size(lines.value(0).toInt(), lines.value(1).toInt());
        return lines.value(2).toInt() % 180 == 0 ? size : size.transposed();
    } catch (const Failure&) {
        return {};
    }
}

QImage readPicture(const QString& path) {
    QImageReader reader(path);
    reader.setDecideFormatFromContent(true);
    reader.setAllocationLimit(0); // Very large pictures are fine too
    const auto image = reader.read();
    if (image.isNull())
        throw Failure(u"Cannot read the picture %1: %2"_s.arg(path, reader.errorString()));
    return image;
}

void writePicture(const QImage& image, const QString& path, const char* format, int quality = -1) {
    makeDir(QFileInfo(path).absolutePath());
    if (!image.save(path, format, quality))
        throw Failure(u"Cannot write %1"_s.arg(path));
}

// What is kept about a wallpaper that was looked at before
class Known {
public:
    explicit Known(const QString& wallpaper)
        : m_picture(wallpaper)
        , m_folder(folderOf(wallpaper)) {
        const bool moves = isVideo(wallpaper) || QFileInfo(wallpaper).suffix().toLower() == u"gif";
        if (!moves)
            return;

        // The first frame stands for the whole video
        m_picture = m_folder + u"/first_frame.png"_s;
        if (!QFileInfo::exists(m_picture)) {
            if (!isVideo(wallpaper)) {
                writePicture(readPicture(wallpaper).convertToFormat(QImage::Format_RGB32), m_picture, "PNG");
            } else {
                makeDir(m_folder);
                const auto code = run({ .command = { u"ffmpeg"_s, u"-y"_s, u"-loglevel"_s, u"error"_s, u"-i"_s,
                                            wallpaper, u"-frames:v"_s, u"1"_s, m_picture } });
                if (code != 0)
                    throw Failure(u"ffmpeg cannot read %1"_s.arg(wallpaper));
            }
        }
        m_folder = folderOf(m_picture);
    }

    [[nodiscard]] QString thumbnail() const {
        const auto path = m_folder + u"/thumbnail.jpg"_s;
        if (!QFileInfo::exists(path))
            writePicture(thumbnailOf(readPicture(m_picture)), path, "JPEG", 75);
        return path;
    }

    // Light or dark mode and the variant that suit it
    void choose(Look& look) const {
        const auto path = m_folder + u"/smart.json"_s;
        auto found = QJsonDocument::fromJson(readFile(path).value_or(QString()).toUtf8()).object();
        if (!found.contains(u"mode"_s) || !found.contains(u"variant"_s)) {
            const QImage image(thumbnail());
            found = { { u"mode"_s, modeFor(image) }, { u"variant"_s, variantFor(image) } };
            writeFile(path, compact(found).toUtf8());
        }
        look.mode = found[u"mode"].toString();
        look.variant = found[u"variant"].toString();
    }

private:
    [[nodiscard]] static QString folderOf(const QString& path) { return cacheDir(u"wallpapers/"_s + hashOf(path)); }

    QString m_picture;
    QString m_folder;
};

QString currentFile() {
    return stateDir(u"wallpaper/path.txt"_s);
}

void setWallpaper(const QString& given, bool smart) {
    const auto path = QFileInfo(given).canonicalFilePath();
    if (path.isEmpty() || !isWallpaper(path))
        throw Failure(u"\"%1\" is not a picture or video"_s.arg(given));

    const Known known(path);
    const auto thumbnail = known.thumbnail();
    writeFile(currentFile(), path.toUtf8());
    linkTo(stateDir(u"wallpaper/current"_s), path);
    linkTo(stateDir(u"wallpaper/thumbnail.jpg"_s), thumbnail);

    auto scheme = Scheme::current();
    if (scheme.look.name == u"dynamic" && smart)
        known.choose(scheme.look);
    scheme.update();
    scheme.save();
    applyColours();

    if (const auto hook = config(u"wallpaper"_s)[u"postHook"].toString(); !hook.isEmpty()) {
        auto variables = scheme.variables();
        variables.insert(u"WALLPAPER_PATH"_s, path);
        variables.insert(u"THUMBNAIL_PATH"_s, thumbnail);
        run({ .command = { u"sh"_s, u"-c"_s, hook }, .quiet = true, .variables = variables });
    }
}

void setRandom(const Arguments& arguments) {
    const auto given = arguments[u"random"_s];
    const auto folder = given.isEmpty()
                            ? ownDir("CAELESTIA_WALLPAPERS_DIR", "XDG_PICTURES_DIR", u"Pictures"_s, u"Wallpapers"_s)
                            : given;
    QStringList found;
    for (QDirIterator it(folder, QDir::Files, QDirIterator::Subdirectories); it.hasNext();) {
        if (const auto path = it.next(); isWallpaper(path))
            found << path;
    }

    // Another one than now
    const auto current = readFile(currentFile()).value_or(QString()).trimmed();
    found.removeIf([&](const QString& path) {
        return QFileInfo(path).canonicalFilePath() == current;
    });
    std::ranges::shuffle(found, *QRandomGenerator::global());

    QSizeF least;
    if (!arguments.has(u"no-filter"_s)) {
        bool valid = true;
        const auto part = arguments.has(u"threshold"_s) ? arguments[u"threshold"_s].toDouble(&valid) : 0.8;
        if (!valid)
            throw Failure(u"--threshold needs a number"_s);
        const auto monitors = hypr::json(u"monitors"_s).toArray();
        for (const auto& monitor : monitors) {
            const QSizeF size(monitor[u"width"].toDouble() * part, monitor[u"height"].toDouble() * part);
            least = least.isEmpty() ? size : least.boundedTo(size);
        }
    }

    // Already in random order, so the first one that is large enough will do
    for (const auto& path : std::as_const(found)) {
        if (const auto size = least.isEmpty() ? QSize() : sizeOf(path);
            least.isEmpty() || (size.width() >= least.width() && size.height() >= least.height())) {
            setWallpaper(path, !arguments.has(u"no-smart"_s));
            return;
        }
    }
    throw Failure(u"There is no other wallpaper in %1"_s.arg(folder));
}

} // namespace

void wallpaper(const Arguments& arguments) {
    const auto current = readFile(currentFile()).value_or(QString()).trimmed();
    const auto shown = arguments[u"print"_s].isEmpty() ? current : arguments[u"print"_s];

    if (arguments.has(u"print"_s) && !shown.isEmpty()) {
        const Known known(shown);
        auto look = Scheme::current().look;
        look.name = u"dynamic"_s;
        if (!arguments.has(u"no-smart"_s))
            known.choose(look);
        say(compact({ { u"name"_s, look.name }, { u"flavour"_s, look.flavour }, { u"mode"_s, look.mode },
            { u"variant"_s, look.variant }, { u"colours"_s, toJson(coloursFrom(known.thumbnail(), look)) } }));
    } else if (arguments.has(u"file"_s)) {
        setWallpaper(arguments[u"file"_s], !arguments.has(u"no-smart"_s));
    } else if (arguments.has(u"random"_s)) {
        setRandom(arguments);
    } else {
        say(current.isEmpty() ? u"No wallpaper set"_s : current);
    }
}

} // namespace sadaf

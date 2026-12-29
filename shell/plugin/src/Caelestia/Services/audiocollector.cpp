#include "audiocollector.hpp"

#include "service.hpp"
#include <algorithm>
#include <mutex>
#include <pipewire/pipewire.h>
#include <qloggingcategory.h>
#include <spa/param/audio/format-utils.h>
#include <span>
#include <vector>

Q_LOGGING_CATEGORY(lcAc, "caelestia.services.ac", QtInfoMsg)
Q_LOGGING_CATEGORY(lcAcWorker, "caelestia.services.ac.worker", QtInfoMsg)

namespace caelestia::services {

PipeWireWorker::PipeWireWorker(AudioCollector& collector)
    : m_collector(collector)
    , m_loop(nullptr)
    , m_wake(nullptr) {
    pw_init(nullptr, nullptr);

    m_loop = pw_main_loop_new(nullptr);
    if (!m_loop) {
        qCWarning(lcAcWorker) << "init: failed to create PipeWire main loop";
        return;
    }

    m_wake = pw_loop_add_event(
        pw_main_loop_get_loop(m_loop),
        [](void* data, uint64_t) {
            static_cast<PipeWireWorker*>(data)->handleWake();
        },
        this);
    if (!m_wake) {
        qCWarning(lcAcWorker) << "init: failed to create wake event";
    }
}

PipeWireWorker::~PipeWireWorker() {
    if (m_loop) {
        pw_main_loop_destroy(m_loop);
    }
    pw_deinit();
}

void PipeWireWorker::run() {
    // Without the event nothing could end the loop
    if (!m_wake || !m_monitor.open()) {
        return;
    }

    wake(); // For a stop or a microphone asked for before the loop runs
    pw_main_loop_run(m_loop);

    m_mic.close();
    m_monitor.close();
}

void PipeWireWorker::stop() {
    m_stopping = true;
    wake();
}

void PipeWireWorker::update() {
    wake();
}

void PipeWireWorker::wake() {
    if (m_wake) {
        pw_loop_signal_event(pw_main_loop_get_loop(m_loop), m_wake);
    }
}

void PipeWireWorker::handleWake() {
    if (m_stopping) {
        pw_main_loop_quit(m_loop);
    } else if (!m_collector.mic()) {
        m_mic.close();
    } else if (!m_mic.handle && !m_mic.open()) {
        qCWarning(lcAcWorker) << "mic stream failed, continuing monitor-only";
    }
}

bool PipeWireWorker::Stream::open() {
    const char* const name = mic ? "caelestia-shell-mic" : "caelestia-shell";

    auto* const props = pw_properties_new(
        PW_KEY_MEDIA_TYPE, "Audio", PW_KEY_MEDIA_CATEGORY, "Capture", PW_KEY_MEDIA_ROLE, "Music", nullptr);
    // Without this, WirePlumber links the stream to the default microphone
    if (!mic) {
        pw_properties_set(props, PW_KEY_STREAM_CAPTURE_SINK, "true");
    }
    pw_properties_set(props, PW_KEY_NODE_PASSIVE, "true");
    pw_properties_set(props, PW_KEY_NODE_VIRTUAL, "true");
    pw_properties_set(props, PW_KEY_STREAM_DONT_REMIX, "false");
    pw_properties_set(props, "channelmix.upmix", "true");

    events.version = PW_VERSION_STREAM_EVENTS;
    events.state_changed = [](void* data, pw_stream_state, pw_stream_state state, const char*) {
        static_cast<Stream*>(data)->stateChanged(state);
    };
    events.process = [](void* data) {
        static_cast<Stream*>(data)->process();
    };

    handle = pw_stream_new_simple(pw_main_loop_get_loop(worker.m_loop), name, props, &events, this);
    if (!handle) {
        qCWarning(lcAcWorker) << "init: failed to create stream" << name;
        return false;
    }

    spa_audio_info_raw info{};
    info.format = SPA_AUDIO_FORMAT_S16;
    info.rate = ac::SAMPLE_RATE;
    info.channels = 1;

    spa_pod_builder builder;
    spa_pod_builder_init(&builder, formatBuffer.data(), static_cast<quint32>(formatBuffer.size()));
    const spa_pod* params[] = { spa_format_audio_raw_build(&builder, SPA_PARAM_EnumFormat, &info) };

    const int success = pw_stream_connect(handle, PW_DIRECTION_INPUT, PW_ID_ANY,
        static_cast<pw_stream_flags>(
            PW_STREAM_FLAG_AUTOCONNECT | PW_STREAM_FLAG_MAP_BUFFERS | PW_STREAM_FLAG_RT_PROCESS),
        params, 1);
    if (success < 0) {
        qCWarning(lcAcWorker) << "init: failed to connect stream" << name;
        close();
        return false;
    }

    return true;
}

void PipeWireWorker::Stream::close() {
    if (!handle) {
        return;
    }

    pw_stream_destroy(handle);
    handle = nullptr;
    if (mic) {
        worker.m_collector.clearMic();
    }
}

void PipeWireWorker::Stream::stateChanged(pw_stream_state state) {
    if (state == PW_STREAM_STATE_PAUSED) {
        // Nothing arrives any more, and the last sound must not stay
        if (mic) {
            worker.m_collector.clearMic();
        } else {
            worker.m_collector.clear();
        }
    } else if (state == PW_STREAM_STATE_ERROR && !mic) {
        pw_main_loop_quit(worker.m_loop);
    }
}

// On PipeWire's realtime thread
void PipeWireWorker::Stream::process() {
    pw_buffer* const buffer = pw_stream_dequeue_buffer(handle);
    if (!buffer) {
        return;
    }

    const auto& data = buffer->buffer->datas[0];
    if (data.data && data.chunk) {
        const auto* const samples = static_cast<const qint16*>(data.data);
        const quint32 count = data.chunk->size / sizeof(qint16);
        if (mic) {
            worker.m_collector.loadMicChunk(samples, count);
        } else {
            worker.m_collector.loadChunk(samples, count);
        }
    }

    pw_stream_queue_buffer(handle, buffer);
}

AudioCollector& AudioCollector::instance() {
    static AudioCollector instance;
    return instance;
}

bool AudioCollector::mic() const {
    return m_mic;
}

void AudioCollector::setMic(bool mic) {
    if (m_mic.exchange(mic) != mic && m_worker) {
        m_worker->update();
    }
}

void AudioCollector::clear() {
    const std::scoped_lock lock(m_samplesLock);
    m_samples.clear();
    m_discardPending.store(true, std::memory_order_release);
}

void AudioCollector::clearMic() {
    auto* micWrite = m_micWriteBuffer.load(std::memory_order_relaxed);
    std::fill(micWrite->begin(), micWrite->end(), 0.0f);

    auto* micOldRead = m_micReadBuffer.exchange(micWrite, std::memory_order_acq_rel);
    m_micWriteBuffer.store(micOldRead, std::memory_order_release);
}

void AudioCollector::loadChunk(const qint16* samples, quint32 count) {
    if (m_discardPending.exchange(false, std::memory_order_acquire)) {
        m_pending.clear();
    }

    const auto toFloat = [](qint16 sample) {
        return sample / 32768.0f;
    };

    // Called on the RT thread, so stash the chunk until the next callback rather than wait on a reader
    const std::unique_lock lock(m_samplesLock, std::try_to_lock);
    if (!lock.owns_lock()) {
        m_pending.push(std::span(samples, count), toFloat);
        return;
    }

    m_pending.pushTo(m_samples);
    m_pending.clear();
    m_samples.push(std::span(samples, count), toFloat);
}

template <typename T> quint32 AudioCollector::readLatest(T* out, quint32 count) {
    if (count == 0 || count > ac::CHUNK_SIZE) {
        count = ac::CHUNK_SIZE;
    }

    const std::span dest(out, count);
    const std::scoped_lock lock(m_samplesLock);

    // Pad the front with silence until the window has filled after a clear
    const auto available = static_cast<size_t>(std::min(m_samples.count(), static_cast<qsizetype>(count)));
    std::ranges::fill(dest.first(count - available), T(0));
    m_samples.copyLatest(dest.last(available), [](float sample) {
        return static_cast<T>(sample);
    });

    return count;
}

quint32 AudioCollector::readChunk(float* out, quint32 count) {
    return readLatest(out, count);
}

quint32 AudioCollector::readChunk(double* out, quint32 count) {
    return readLatest(out, count);
}

void AudioCollector::loadMicChunk(const qint16* samples, quint32 count) {
    if (count > ac::CHUNK_SIZE) {
        count = ac::CHUNK_SIZE;
    }

    auto* writeBuffer = m_micWriteBuffer.load(std::memory_order_relaxed);
    std::transform(samples, samples + count, writeBuffer->begin(), [](qint16 sample) {
        return sample / 32768.0f;
    });

    auto* oldRead = m_micReadBuffer.exchange(writeBuffer, std::memory_order_acq_rel);
    m_micWriteBuffer.store(oldRead, std::memory_order_release);
}

quint32 AudioCollector::readMicChunk(double* out, quint32 count) {
    if (count == 0 || count > ac::CHUNK_SIZE) {
        count = ac::CHUNK_SIZE;
    }

    auto* readBuffer = m_micReadBuffer.load(std::memory_order_acquire);
    std::transform(readBuffer->begin(), readBuffer->begin() + count, out, [](float sample) {
        return static_cast<double>(sample);
    });

    return count;
}

AudioCollector::AudioCollector(QObject* parent)
    : Service(parent)
    , m_samples(ac::CHUNK_SIZE)
    , m_pending(ac::CHUNK_SIZE)
    , m_discardPending(false)
    , m_micBuffer1(ac::CHUNK_SIZE)
    , m_micBuffer2(ac::CHUNK_SIZE)
    , m_micReadBuffer(&m_micBuffer1)
    , m_micWriteBuffer(&m_micBuffer2) {}

AudioCollector::~AudioCollector() {
    AudioCollector::stop();
}

void AudioCollector::start() {
    if (m_worker) {
        return;
    }

    clear();
    clearMic();

    m_worker = std::make_unique<PipeWireWorker>(*this);
    m_thread = std::thread(&PipeWireWorker::run, m_worker.get());
}

void AudioCollector::stop() {
    if (m_worker) {
        m_worker->stop();
        m_thread.join();
        m_worker.reset();
    }
}

} // namespace caelestia::services

#pragma once

#include "service.hpp"
#include "util/ringbuffer.hpp"
#include <array>
#include <atomic>
#include <memory>
#include <pipewire/pipewire.h>
#include <qqmlintegration.h>
#include <thread>
#include <vector>

namespace caelestia::services {

namespace ac {

constexpr quint32 SAMPLE_RATE = 44100;
constexpr quint32 CHUNK_SIZE = 512;

// Lockable which never makes the RT writer wait, as it only try_locks. Readers spin, they only wait on a short copy.
class SpinLock {
public:
    void lock() {
        while (m_flag.test_and_set(std::memory_order_acquire)) {
            while (m_flag.test(std::memory_order_relaxed))
                std::this_thread::yield();
        }
    }

    bool try_lock() { // NOLINT(readability-identifier-naming): Lockable requirement
        return !m_flag.test_and_set(std::memory_order_acquire);
    }

    void unlock() { m_flag.clear(std::memory_order_release); }

private:
    std::atomic_flag m_flag;
};

} // namespace ac

class AudioCollector;

// Owns the PipeWire loop and its streams. Sleeps until PipeWire or another thread has something for it.
class PipeWireWorker {
public:
    explicit PipeWireWorker(AudioCollector& collector);
    ~PipeWireWorker();
    PipeWireWorker(const PipeWireWorker&) = delete;
    PipeWireWorker& operator=(const PipeWireWorker&) = delete;

    void run(); // Until stop(), in a thread of its own

    // From any thread
    void stop();
    void update(); // The collector's mic() changed

private:
    // The events and format are read after connecting has returned, so they live as long as the stream
    struct Stream {
        PipeWireWorker& worker;
        const bool mic;
        pw_stream* handle = nullptr;
        pw_stream_events events = {};
        std::array<uint8_t, 512> formatBuffer = {};

        bool open();
        void close();
        void stateChanged(pw_stream_state state);
        void process();
    };

    AudioCollector& m_collector;
    pw_main_loop* m_loop;
    spa_source* m_wake;
    std::atomic<bool> m_stopping = false;
    Stream m_monitor{ *this, false };
    Stream m_mic{ *this, true };

    void wake();
    void handleWake();
};

class AudioCollector : public Service {
    Q_OBJECT

public:
    AudioCollector(const AudioCollector&) = delete;
    AudioCollector& operator=(const AudioCollector&) = delete;

    static AudioCollector& instance();

    // Opening the microphone lights its indicator, so only while something uses it
    [[nodiscard]] bool mic() const;
    void setMic(bool mic);

    void clear();
    void clearMic();
    void loadChunk(const qint16* samples, quint32 count);
    void loadMicChunk(const qint16* samples, quint32 count);
    quint32 readChunk(float* out, quint32 count = 0);
    quint32 readChunk(double* out, quint32 count = 0);
    quint32 readMicChunk(double* out, quint32 count = 0);

private:
    explicit AudioCollector(QObject* parent = nullptr);
    ~AudioCollector();

    std::unique_ptr<PipeWireWorker> m_worker;
    std::thread m_thread;
    std::atomic<bool> m_mic = false;
    util::RingBuffer<float> m_samples;
    ac::SpinLock m_samplesLock;
    util::RingBuffer<float> m_pending; // Writer thread only, holds chunks which arrived while a reader had the lock
    std::atomic<bool> m_discardPending;
    std::vector<float> m_micBuffer1;
    std::vector<float> m_micBuffer2;
    std::atomic<std::vector<float>*> m_micReadBuffer;
    std::atomic<std::vector<float>*> m_micWriteBuffer;

    template <typename T> quint32 readLatest(T* out, quint32 count);

    void start() override;
    void stop() override;
};

} // namespace caelestia::services

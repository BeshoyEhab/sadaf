#pragma once

#include "service.hpp"
#include <qqmlintegration.h>
#include <qtimer.h>

namespace caelestia::services {

class AudioProcessor : public QObject {
    Q_OBJECT

public:
    explicit AudioProcessor(QObject* parent = nullptr);
    ~AudioProcessor();

    void init();

public slots:
    void start();
    void stop();

protected:
    virtual void process() = 0;
    void setQuiet(bool quiet); // Looks for sound less often until there is some

private:
    QTimer* m_timer = nullptr;
};

class AudioProvider : public Service {
    Q_OBJECT

public:
    explicit AudioProvider(QObject* parent = nullptr);
    ~AudioProvider();

protected:
    AudioProcessor* m_processor;

    void init();
    void start() override;
    void stop() override;

private:
    QThread* m_thread;
};

} // namespace caelestia::services

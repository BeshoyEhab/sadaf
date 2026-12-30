#pragma once

#include "audioprovider.hpp"
#include "noisegate.hpp"
#include <cava/cavacore.h>
#include <qqmlintegration.h>

namespace caelestia::services {

class CavaProcessor : public AudioProcessor {
    Q_OBJECT

public:
    explicit CavaProcessor(QObject* parent = nullptr);
    ~CavaProcessor();

    void setBars(int bars);

signals:
    void valuesChanged(const QVector<double>& values);

protected:
    void process() override;

private:
    struct cava_plan* m_plan;
    double* m_in;
    double* m_micIn;
    double* m_out;
    NoiseGate m_micGate;
    // The speakers: below -54 dB nobody hears it (the pauses of a call), and cava would turn it up
    NoiseGate m_speakerGate{ 0.002, 0.001 };

    int m_bars;
    QVector<double> m_values;
    QVector<double> m_scratch;

    [[nodiscard]] bool isQuiet(qsizetype count) const;
    void reload();
    void initCava();
    void cleanup();
};

class CavaProvider : public AudioProvider {
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(int bars READ bars WRITE setBars NOTIFY barsChanged)

    // Listen to the microphone too, while the values are in use
    Q_PROPERTY(bool mic READ mic WRITE setMic NOTIFY micChanged)

    Q_PROPERTY(QVector<double> values READ values NOTIFY valuesChanged)

public:
    explicit CavaProvider(QObject* parent = nullptr);

    [[nodiscard]] int bars() const;
    void setBars(int bars);

    [[nodiscard]] bool mic() const;
    void setMic(bool mic);

    [[nodiscard]] QVector<double> values() const;

signals:
    void barsChanged();
    void micChanged();
    void valuesChanged();

private:
    int m_bars;
    bool m_mic = false;
    bool m_active = false;
    QVector<double> m_values;

    void start() override;
    void stop() override;
    void updateValues(const QVector<double>& values);
};

} // namespace caelestia::services

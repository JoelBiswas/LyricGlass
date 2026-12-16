import AVFoundation
import Speech

@MainActor final class VocalListener {
    private lazy var recognizer = SFSpeechRecognizer(locale:Locale(identifier:"en-US"))
    private var job:SFSpeechRecognitionTask?
    private var request:SFSpeechAudioBufferRecognitionRequest?
    private var epoch = 0
    private var origin = 0.0, rate = 0.0, seconds = 0.0, retry = 0.0
    var available:Bool { recognizer?.supportsOnDeviceRecognition == true }
    func stop() {
        epoch += 1
        job?.cancel()
        job = nil
        request = nil
        seconds = 0
    }

    func append(_ samples:[Float], hz:Double, position:Double, speed:Double,
                report:@escaping ([(String,Double)]) -> Void) {
        guard let recognizer, available, speed > 0, ProcessInfo.processInfo.systemUptime >= retry,
              let format = AVAudioFormat(standardFormatWithSampleRate:hz,channels:1),
              let buffer = AVAudioPCMBuffer(pcmFormat:format,frameCapacity:AVAudioFrameCount(samples.count)) else { return }
        if speed != rate || seconds > 45 || abs(position-origin-seconds*rate) > 0.4 { stop() }
        if request == nil {
            origin = position
            rate = speed
            let ticket = epoch, start = position
            let input = SFSpeechAudioBufferRecognitionRequest()
            input.requiresOnDeviceRecognition = true
            input.shouldReportPartialResults = true
            request = input
            job = recognizer.recognitionTask(with:input) { [weak self] result,error in
                DispatchQueue.main.async {
                    guard let self, self.epoch == ticket else { return }
                    if let result {
                        let segments = result.bestTranscription.segments
                        if result.isFinal || segments.contains(where:{ $0.timestamp > 0 }) {
                            report(segments.suffix(result.isFinal ? segments.count : 18).map { ($0.substring,start+$0.timestamp*speed) })
                        }
                    }
                    if error != nil || result?.isFinal == true {
                        self.stop()
                        if error != nil { self.retry = ProcessInfo.processInfo.systemUptime + 5 }
                    }
                }
            }
        }
        buffer.frameLength = buffer.frameCapacity
        samples.withUnsafeBufferPointer { p in
            buffer.floatChannelData![0].update(from:p.baseAddress!,count:p.count)
        }
        request?.append(buffer)
        seconds += Double(samples.count)/hz
    }
}

// [INPUT]: 依赖 Carbon (TIS)、CoreAudio、CoreWLAN、IOKit.ps、Network 与 Core/StatusTrioIconRenderer (StatusTrioSnapshot)
// [OUTPUT]: 提供免额外权限的轻量系统状态监听器 StatusTrioMonitor，实时采集电量、Wi-Fi 信号、系统音量（连续标量与四点档位）与当前键盘输入法
// [POS]: Core 模块的硬件状态采集子系统，仅在用户开启 Status Trio 菜单栏图标时由 AppState 启动
// [PROTOCOL]: Update this header on change, then check GEMINI.md

import Carbon
import CoreAudio
import CoreWLAN
import Foundation
import IOKit.ps
import Network

// ============================================================================
// 无锁底层采集原语（仅在串行后台队列调用，绝不阻塞主线程）
// ============================================================================

private enum SystemStatusReaders {
    struct BatteryInfo: Sendable {
        let progress: Double
        let isPresent: Bool
        let isCharging: Bool
    }

    struct VolumeInfo: Sendable {
        let scalar: Double
        let steps: Int
        let defaultDeviceID: AudioDeviceID?
    }

    static func readBattery() -> BatteryInfo {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef] else {
            return BatteryInfo(progress: 1.0, isPresent: false, isCharging: false)
        }

        for source in sources {
            guard let desc = IOPSGetPowerSourceDescription(snapshot, source)?.takeUnretainedValue() as? [String: Any],
                  desc[kIOPSTypeKey] as? String == kIOPSInternalBatteryType else {
                continue
            }

            let current = (desc[kIOPSCurrentCapacityKey] as? NSNumber)?.doubleValue ?? 100
            let maximum = max(1.0, (desc[kIOPSMaxCapacityKey] as? NSNumber)?.doubleValue ?? 100)
            let isPresent = (desc[kIOPSIsPresentKey] as? Bool) ?? true
            let isCharging = (desc[kIOPSIsChargingKey] as? Bool) ?? false
            let progress = min(1.0, max(0.0, current / maximum))
            return BatteryInfo(progress: progress, isPresent: isPresent, isCharging: isCharging)
        }

        return BatteryInfo(progress: 1.0, isPresent: false, isCharging: false)
    }

    static func readWiFi(pathSatisfied: Bool?) -> TrioWiFiState {
        guard let interface = CWWiFiClient.shared().interface() else {
            return pathSatisfied == true ? .connected(bars: 3) : .disconnected
        }

        guard interface.powerOn() else {
            return .off
        }

        guard interface.serviceActive() else {
            return .disconnected
        }

        if pathSatisfied == false {
            return .noInternet
        }

        let rssi = interface.rssiValue()
        // rssiValue() 在瞬态读不到时可能返回 0，此时避免错误显示为空信号
        let bars = rssi == 0 ? 3 : StatusTrioSnapshot.wifiBars(rssi: rssi)
        return .connected(bars: max(1, bars))
    }

    static func readVolume() -> VolumeInfo {
        guard let deviceID = defaultOutputDeviceID() else {
            return VolumeInfo(scalar: 0, steps: 0, defaultDeviceID: nil)
        }

        let muted = isDeviceMuted(deviceID)
        let scalar = readOutputVolumeScalar(deviceID)
        let steps = StatusTrioSnapshot.volumeSteps(scalar: scalar, isMuted: muted)
        let effectiveScalar = muted ? 0 : min(1.0, max(0.0, scalar ?? 0))
        return VolumeInfo(scalar: effectiveScalar, steps: steps, defaultDeviceID: deviceID)
    }

    static func defaultOutputDeviceID() -> AudioDeviceID? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var deviceID = AudioDeviceID(0)
        var dataSize = UInt32(MemoryLayout<AudioDeviceID>.size)
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &dataSize,
            &deviceID
        )
        guard status == noErr, deviceID != kAudioObjectUnknown else {
            return nil
        }
        return deviceID
    }

    private static func readOutputVolumeScalar(_ deviceID: AudioDeviceID) -> Double? {
        let candidateElements: [AudioObjectPropertyElement] = [
            kAudioObjectPropertyElementMain,
            1,
            2,
        ]

        if let mainScalar = readFloat32Property(
            objectID: deviceID,
            selector: kAudioDevicePropertyVolumeScalar,
            scope: kAudioObjectPropertyScopeOutput,
            element: kAudioObjectPropertyElementMain
        ) {
            return Double(mainScalar)
        }

        let channelValues = candidateElements.dropFirst().compactMap { element in
            readFloat32Property(
                objectID: deviceID,
                selector: kAudioDevicePropertyVolumeScalar,
                scope: kAudioObjectPropertyScopeOutput,
                element: element
            )
        }
        guard !channelValues.isEmpty else { return nil }
        let avg = channelValues.reduce(Float32(0), +) / Float32(channelValues.count)
        return Double(avg)
    }

    private static func isDeviceMuted(_ deviceID: AudioDeviceID) -> Bool {
        let elements: [AudioObjectPropertyElement] = [
            kAudioObjectPropertyElementMain,
            1,
            2,
        ]
        for element in elements {
            if let muted = readUInt32Property(
                objectID: deviceID,
                selector: kAudioDevicePropertyMute,
                scope: kAudioObjectPropertyScopeOutput,
                element: element
            ) {
                if muted != 0 { return true }
                if element == kAudioObjectPropertyElementMain { return false }
            }
        }
        return false
    }

    private static func readFloat32Property(
        objectID: AudioObjectID,
        selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope,
        element: AudioObjectPropertyElement
    ) -> Float32? {
        var address = AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: element)
        guard AudioObjectHasProperty(objectID, &address) else { return nil }
        var value: Float32 = 0
        var size = UInt32(MemoryLayout<Float32>.size)
        let status = AudioObjectGetPropertyData(objectID, &address, 0, nil, &size, &value)
        guard status == noErr, value.isFinite else { return nil }
        return value
    }

    private static func readUInt32Property(
        objectID: AudioObjectID,
        selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope,
        element: AudioObjectPropertyElement
    ) -> UInt32? {
        var address = AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: element)
        guard AudioObjectHasProperty(objectID, &address) else { return nil }
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        let status = AudioObjectGetPropertyData(objectID, &address, 0, nil, &size, &value)
        guard status == noErr else { return nil }
        return value
    }
}

// ============================================================================
// 主线程协调的轻量硬件状态监听器（按需启停）
// ============================================================================

@MainActor
final class StatusTrioMonitor {
    private final class BatteryCallbackBox: @unchecked Sendable {
        weak var monitor: StatusTrioMonitor?
        init(monitor: StatusTrioMonitor) { self.monitor = monitor }
    }

    private let ioQueue = DispatchQueue(label: "com.clickagain.statustrio.io", qos: .utility)

    private var isRunning = false
    private var pathMonitor: NWPathMonitor?
    private var latestPathSatisfied: Bool?
    private var powerRunLoopSource: CFRunLoopSource?
    private var batteryCallbackBox: Unmanaged<BatteryCallbackBox>?
    private var pollingTask: Task<Void, Never>?

    private var systemAudioListenerBlock: AudioObjectPropertyListenerBlock?
    private var observedAudioDeviceID: AudioDeviceID?
    private var deviceAudioListenerBlock: AudioObjectPropertyListenerBlock?
    private var inputSourceObserver: NSObjectProtocol?
    private var latestInputSourceBadge: String = "A"

    private(set) var snapshot: StatusTrioSnapshot = .preview
    var onSnapshotChange: ((StatusTrioSnapshot) -> Void)?

    func start() {
        guard !isRunning else { return }
        isRunning = true

        latestInputSourceBadge = readCurrentInputSourceBadge()
        installBatteryObserver()
        installNetworkObserver()
        installSystemAudioObserver()
        installInputSourceObserver()
        startPeriodicWiFiRefresh()
        refreshAll()
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false

        pollingTask?.cancel()
        pollingTask = nil

        removeBatteryObserver()
        removeNetworkObserver()
        removeAllAudioObservers()
        removeInputSourceObserver()
    }

    // ========================================================================
    // 异步刷新与状态合并
    // ========================================================================

    func refreshAll() {
        guard isRunning else { return }
        let pathSatisfied = latestPathSatisfied
        latestInputSourceBadge = readCurrentInputSourceBadge()
        let inputBadge = latestInputSourceBadge

        ioQueue.async { [weak self] in
            let battery = SystemStatusReaders.readBattery()
            let wifi = SystemStatusReaders.readWiFi(pathSatisfied: pathSatisfied)
            let volume = SystemStatusReaders.readVolume()

            let next = StatusTrioSnapshot(
                batteryProgress: battery.progress,
                isBatteryPresent: battery.isPresent,
                isCharging: battery.isCharging,
                wifiState: wifi,
                volumeScalar: volume.scalar,
                volumeSteps: volume.steps,
                inputSourceBadge: inputBadge
            )

            Task { @MainActor [weak self] in
                guard let self, self.isRunning else { return }
                self.rebindDeviceAudioObserverIfNeeded(deviceID: volume.defaultDeviceID)
                self.publishIfChanged(next)
            }
        }
    }

    private func publishIfChanged(_ next: StatusTrioSnapshot) {
        guard next != snapshot else { return }
        snapshot = next
        onSnapshotChange?(next)
    }

    // ========================================================================
    // 1. IOKit 电源状态通知
    // ========================================================================

    private func installBatteryObserver() {
        let box = Unmanaged.passRetained(BatteryCallbackBox(monitor: self))
        batteryCallbackBox = box

        let callback: IOPowerSourceCallbackType = { context in
            guard let context else { return }
            let holder = Unmanaged<BatteryCallbackBox>.fromOpaque(context).takeUnretainedValue()
            Task { @MainActor [weak monitor = holder.monitor] in
                monitor?.refreshAll()
            }
        }

        if let source = IOPSNotificationCreateRunLoopSource(callback, box.toOpaque())?.takeRetainedValue() {
            powerRunLoopSource = source
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        }
    }

    private func removeBatteryObserver() {
        if let source = powerRunLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
            powerRunLoopSource = nil
        }
        if let box = batteryCallbackBox {
            box.release()
            batteryCallbackBox = nil
        }
    }

    // ========================================================================
    // 2. Network.framework 路径变更监听 + 低频 RSSI 刷新
    // ========================================================================

    private func installNetworkObserver() {
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] path in
            let satisfied = (path.status == .satisfied)
            Task { @MainActor [weak self] in
                guard let self, self.isRunning else { return }
                self.latestPathSatisfied = satisfied
                self.refreshAll()
            }
        }
        monitor.start(queue: ioQueue)
        pathMonitor = monitor
    }

    private func removeNetworkObserver() {
        pathMonitor?.cancel()
        pathMonitor = nil
        latestPathSatisfied = nil
    }

    private func startPeriodicWiFiRefresh() {
        pollingTask?.cancel()
        pollingTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(15))
                guard !Task.isCancelled, let self, self.isRunning else { break }
                self.refreshAll()
            }
        }
    }

    // ========================================================================
    // 3. CoreAudio 默认输出设备切换与音量/静音实时监听
    // ========================================================================

    private func installSystemAudioObserver() {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            Task { @MainActor [weak self] in
                self?.refreshAll()
            }
        }
        systemAudioListenerBlock = block
        AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            ioQueue,
            block
        )
    }

    private func rebindDeviceAudioObserverIfNeeded(deviceID: AudioDeviceID?) {
        guard deviceID != observedAudioDeviceID else { return }
        removeDeviceAudioObserver()

        guard let deviceID, deviceID != kAudioObjectUnknown else { return }
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            Task { @MainActor [weak self] in
                self?.refreshAll()
            }
        }

        let selectors: [AudioObjectPropertySelector] = [
            kAudioDevicePropertyVolumeScalar,
            kAudioDevicePropertyMute,
        ]
        for selector in selectors {
            var address = AudioObjectPropertyAddress(
                mSelector: selector,
                mScope: kAudioObjectPropertyScopeOutput,
                mElement: kAudioObjectPropertyElementWildcard
            )
            AudioObjectAddPropertyListenerBlock(deviceID, &address, ioQueue, block)
        }

        observedAudioDeviceID = deviceID
        deviceAudioListenerBlock = block
    }

    private func removeDeviceAudioObserver() {
        guard let deviceID = observedAudioDeviceID, let block = deviceAudioListenerBlock else {
            observedAudioDeviceID = nil
            deviceAudioListenerBlock = nil
            return
        }

        let selectors: [AudioObjectPropertySelector] = [
            kAudioDevicePropertyVolumeScalar,
            kAudioDevicePropertyMute,
        ]
        for selector in selectors {
            var address = AudioObjectPropertyAddress(
                mSelector: selector,
                mScope: kAudioObjectPropertyScopeOutput,
                mElement: kAudioObjectPropertyElementWildcard
            )
            AudioObjectRemovePropertyListenerBlock(deviceID, &address, ioQueue, block)
        }

        observedAudioDeviceID = nil
        deviceAudioListenerBlock = nil
    }

    private func removeAllAudioObservers() {
        removeDeviceAudioObserver()
        if let block = systemAudioListenerBlock {
            var address = AudioObjectPropertyAddress(
                mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain
            )
            AudioObjectRemovePropertyListenerBlock(
                AudioObjectID(kAudioObjectSystemObject),
                &address,
                ioQueue,
                block
            )
            systemAudioListenerBlock = nil
        }
    }

    // ========================================================================
    // 4. Carbon TIS 实时键盘输入法监听（免权限、零轮询）
    // ========================================================================

    private func installInputSourceObserver() {
        guard inputSourceObserver == nil else { return }
        let name = Notification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String)
        inputSourceObserver = DistributedNotificationCenter.default().addObserver(
            forName: name,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isRunning else { return }
                self.updateInputSourceBadge()
                // TIS 偶发在通知抵达后极短时间内才提交切换，补充一次轻延迟复检
                try? await Task.sleep(for: .milliseconds(80))
                guard self.isRunning else { return }
                self.updateInputSourceBadge()
            }
        }
    }

    private func removeInputSourceObserver() {
        if let token = inputSourceObserver {
            DistributedNotificationCenter.default().removeObserver(token)
            inputSourceObserver = nil
        }
    }

    private func updateInputSourceBadge() {
        let badge = readCurrentInputSourceBadge()
        guard badge != latestInputSourceBadge else { return }
        latestInputSourceBadge = badge
        var updated = snapshot
        updated.inputSourceBadge = badge
        publishIfChanged(updated)
    }

    private func readCurrentInputSourceBadge() -> String {
        guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else {
            return "A"
        }
        let sourceID = tisStringProperty(source, kTISPropertyInputSourceID)
        let localizedName = tisStringProperty(source, kTISPropertyLocalizedName)
        let languages = tisStringArrayProperty(source, kTISPropertyInputSourceLanguages)
        return StatusTrioSnapshot.inputSourceBadge(
            sourceID: sourceID,
            languages: languages,
            localizedName: localizedName
        )
    }

    private func tisStringProperty(_ source: TISInputSource, _ key: CFString) -> String? {
        guard let ptr = TISGetInputSourceProperty(source, key) else { return nil }
        return Unmanaged<AnyObject>.fromOpaque(ptr).takeUnretainedValue() as? String
    }

    private func tisStringArrayProperty(_ source: TISInputSource, _ key: CFString) -> [String] {
        guard let ptr = TISGetInputSourceProperty(source, key) else { return [] }
        return (Unmanaged<AnyObject>.fromOpaque(ptr).takeUnretainedValue() as? [String]) ?? []
    }
}

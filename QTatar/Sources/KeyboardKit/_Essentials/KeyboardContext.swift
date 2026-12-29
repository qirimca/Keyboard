//
//  KeyboardContext.swift
//  KeyboardKit
//
//  Created by Daniel Saidi on 2020-06-15.
//  Copyright © 2020-2024 Daniel Saidi. All rights reserved.
//

import Combine
import Foundation
import SwiftUI

#if canImport(UIKit)
import UIKit
#endif

/**
 This class provides keyboard extensions with contextual and
 observable information about the keyboard extension.

 This class will continuously sync with the input controller
 to updated its state. It's also extensively used within the
 library, to make keyboard-related decisions.
 
 For instance, you can change the ``keyboardType`` to change
 which kind of keyboard that is rendered.

 You can use ``locale`` to get & set the raw keyboard locale
 or use the properties and functions that allows us to use a
 ``KeyboardLocale``. If ``locales`` has multiple values, the
 ``selectNextLocale()`` function toggles through the locales.
 
 KeyboardKit automatically creates an instance of this class
 and injects it into ``KeyboardInputViewController/state``.
 */
public class KeyboardContext: ObservableObject {

    public init() {}

    
    // MARK: - Published Properties
    
    /// Set this to override the ``autocapitalizationType``.
    @Published
    public var autocapitalizationTypeOverride: Keyboard.AutocapitalizationType?

    /// The current device type.
    @Published
    public var deviceType: DeviceType = .current

    /// Whether or not the keyboard has a dictation key.
    @Published
    public var hasDictationKey: Bool = false

    /// Whether or not the extension has full access.
    @Published
    public var hasFullAccess: Bool = false

    /// The bundle ID of the keyboard host application.
    @Published
    public var hostApplicationBundleId: String?
    
    /// The current interface orientation.
    @Published
    public var interfaceOrientation: InterfaceOrientation = .portrait

    /// Whether or not autocapitalization is enabled.
    @Published
    public var isAutoCapitalizationEnabled = true

    /// Whether the iPad extension has a compact width (less than 420 points).
    /// This is a layout observation, not a query of the system keyboard mode.
    @Published
    public var isKeyboardFloating = false

    /// Whether or not the iPad keyboard is in split (thumb-cluster) mode.
    @Published
    public var isKeyboardSplit = false


    /// Whether or not a space drag gesture is active.
    @Published
    public var isSpaceDragGestureActive = false
    
    public func setIsSpaceDragGestureActive(
        _ value: Bool,
        animated: Bool
    ) {
        if animated {
            withAnimation { isSpaceDragGestureActive = value }
        } else {
            isSpaceDragGestureActive = value
        }
    }

    /// An optional dictation replacement action.
    @Published
    public var keyboardDictationReplacement: KeyboardAction?

    /// The keyboard type that is currently used.
    @Published
    public var keyboardType = Keyboard.KeyboardType.alphabetic(.lowercased)

    /// The locale that is currently being used.
    @Published
    public var locale = Locale.current

    /// The locales that are currently available.
    @Published
    public var locales: [Locale] = [.current]

    /// The locale to use when displaying other locales.
    @Published
    public var localePresentationLocale: Locale?

    /// Whether or not to add an input mode switch key.
    @Published
    public var needsInputModeSwitchKey = false

    /// Whether or not the context prefers autocomplete.
    @Published
    public var prefersAutocomplete = true

    /// The primary language that is currently being used.
    @Published
    public var primaryLanguage: String?

    /// The current screen size (avoid using this).
    @Published
    public var screenSize = CGSize.zero

    /// The space long press behavior to use.
    @Published
    public var spaceLongPressBehavior = Gestures.SpaceLongPressBehavior.moveInputCursor

    /// Set when the user taps the ABC key inside a `.numbersAndPunctuation` field. Until the next input session
    /// the preferred keyboard type no longer forces the numeric page back.
    public var hasChosenLettersInNumericField = false

    private static let sharedAppGroupDefaults = UserDefaults(suiteName: "group.crh.key.keyboardplus")

    /// The active iPhone Portrait one-handed mode ("off", "left", "right").
    @Published
    public var oneHandedMode: String = {
        let raw = KeyboardContext.sharedAppGroupDefaults?.string(forKey: "crh.key.oneHandedMode")
            ?? UserDefaults.standard.string(forKey: "crh.key.oneHandedMode")
            ?? "off"
        return (raw == "left" || raw == "right") ? raw : "off"
    }()

    /// Effective one-handed mode (active only on iPhone in Portrait orientation).
    public var effectiveOneHandedMode: String {
        guard deviceType == .phone, !isKeyboardFloating, interfaceOrientation.isPortrait else { return "off" }
        return (oneHandedMode == "left" || oneHandedMode == "right") ? oneHandedMode : "off"
    }

    /// Persist and publish an updated one-handed mode ("off", "left", "right").
    public func setOneHandedMode(_ mode: String) {
        let normalized = (mode == "left" || mode == "right") ? mode : "off"
        if oneHandedMode != normalized {
            oneHandedMode = normalized
        }
        renderVersion &+= 1
        Self.sharedAppGroupDefaults?.set(normalized, forKey: "crh.key.oneHandedMode")
        if Bundle.main.bundleIdentifier == "crh.key.keyboard" {
            Self.sharedAppGroupDefaults?.set(normalized, forKey: "crh.key.lastSeenStd.crh.key.oneHandedMode")
            Self.sharedAppGroupDefaults?.set(normalized, forKey: "crh.key.lastSynced.crh.key.oneHandedMode")
            UserDefaults.standard.set(normalized, forKey: "crh.key.oneHandedMode")
        }
        #if os(iOS)
        DispatchQueue.global(qos: .userInitiated).async {
            CFPreferencesAppSynchronize("group.crh.key.keyboardplus" as CFString)
            CFNotificationCenterPostNotification(
                CFNotificationCenterGetDarwinNotifyCenter(),
                CFNotificationName("crh.key.oneHandedModeDidChange" as CFString),
                nil,
                nil,
                true
            )
        }
        #endif
    }

    /// Incremented whenever non-published traits or shared preferences change so SwiftUI rebuilds the keyboard layout immediately.
    @Published
    public var renderVersion: Int = 0
    
    
    #if os(iOS) || os(tvOS) || os(visionOS)
    
    // MARK: - iOS/tvOS proxy properties
    
    /// The original text document proxy.
    @Published
    public var originalTextDocumentProxy: UITextDocumentProxy = .preview

    /// The text document proxy that is currently active.
    public var textDocumentProxy: UITextDocumentProxy {
        textInputProxy ?? originalTextDocumentProxy
    }
    
    /// A custom text proxy to which text can be routed.
    @Published
    public var textInputProxy: TextInputProxy?

    /// Set this to override the ``textDocumentProxy`` keyboard type (e.g. for live in-app sandbox testing).
    public var proxyKeyboardTypeOverride: UIKeyboardType?
    
    
    // MARK: - iOS/tvOS properties

    /// The text input mode of the input controller.
    @Published
    public var textInputMode: UITextInputMode?

    /// The input controller's current trait collection.
    @Published
    public var traitCollection = UITraitCollection()
    #endif
}


// MARK: - Public iOS/tvOS Properties

#if os(iOS) || os(tvOS) || os(visionOS)
public extension KeyboardContext {

    /// The current trait collection's color scheme.
    var colorScheme: ColorScheme {
        traitCollection.userInterfaceStyle == .dark ? .dark : .light
    }

    /// The current keyboard appearance.
    var keyboardAppearance: UIKeyboardAppearance {
        textDocumentProxy.keyboardAppearance ?? .default
    }

    /// Whether the keyboard must show its own key for switching keyboards (Globe).
    ///
    /// The system flag ``needsInputModeSwitchKey`` decides. The only addition is an
    /// iPhone-only app running on iPad, which has no system bar with a Globe button,
    /// so a missing key there would leave the user with no way to switch keyboards.
    var shouldShowInputModeSwitchKey: Bool {
        needsInputModeSwitchKey || Self.isPhoneAppOnPad(
            deviceModel: UIDevice.current.model,
            idioms: [UIDevice.current.userInterfaceIdiom, traitCollection.userInterfaceIdiom]
        )
    }

    /// Whether iPad hardware reports an iPhone interface, as it can for iPhone-only apps.
    static func isPhoneAppOnPad(
        deviceModel: String,
        idioms: [UIUserInterfaceIdiom]
    ) -> Bool {
        deviceModel.hasPrefix("iPad") && idioms.contains(.phone)
    }
}
#endif


// MARK: - Public Properties

public extension KeyboardContext {

    /// The autocapitalization type to use.
    ///
    /// This value comes from the ``textDocumentProxy``. The
    /// ``autocapitalizationTypeOverride`` value can be used
    /// to overrides this property.
    var autocapitalizationType: Keyboard.AutocapitalizationType? {
        #if os(iOS) || os(tvOS) || os(visionOS)
        autocapitalizationTypeOverride ?? textDocumentProxy.autocapitalizationType?.keyboardType
        #else
        autocapitalizationTypeOverride ?? nil
        #endif
    }

    /// Whether or not to use a dark color scheme.
    var hasDarkColorScheme: Bool {
        #if os(iOS) || os(tvOS) || os(visionOS)
        colorScheme == .dark || keyboardAppearance == .dark
        #else
        false
        #endif
    }
    
    /// Whether or not the context has multiple locales.
    var hasMultipleLocales: Bool {
        locales.count > 1
    }

    /// Map the current ``locale`` to a ``KeyboardLocale``.
    var keyboardLocale: KeyboardLocale? {
        KeyboardLocale.allCases.first { $0.localeIdentifier == locale.identifier }
    }
}


// MARK: - Public Functions

public extension KeyboardContext {

    /// Whether or not the context has a certain locale.
    func hasKeyboardLocale(
        _ locale: KeyboardLocale
    ) -> Bool {
        self.locale.identifier == locale.localeIdentifier
    }

    /// Whether or not a certain keyboard type is selected.
    func hasKeyboardType(
        _ type: Keyboard.KeyboardType
    ) -> Bool {
        keyboardType == type
    }

    /// Select the next locale in ``locales``.
    ///
    /// This will loop through all locales in ``locales``.
    func selectNextLocale() {
        let fallback = locales.first ?? locale
        guard let currentIndex = locales.firstIndex(of: locale) else { return locale = fallback }
        let nextIndex = currentIndex.advanced(by: 1)
        guard locales.count > nextIndex else { return locale = fallback }
        locale = locales[nextIndex]
    }

    /// Set ``keyboardType`` to the provided type.
    func setKeyboardType(_ type: Keyboard.KeyboardType) {
        keyboardType = type
    }

    /// Set ``locale`` to the provided locale.
    func setLocale(_ locale: Locale) {
        self.locale = locale
    }

    /// Set ``locale`` to the provided keyboard locale.
    func setLocale(_ locale: KeyboardLocale) {
        self.locale = locale.locale
    }

    /// Set ``locales`` to the provided locales.
    func setLocales(_ locales: [Locale]) {
        self.locales = locales
    }

    /// Set ``locales`` to the provided keyboard locales.
    func setLocales(_ locales: [KeyboardLocale]) {
        self.locales = locales.map { $0.locale }
    }
}


// MARK: - iOS/tvOS syncing

#if os(iOS) || os(tvOS) || os(visionOS)
public extension KeyboardContext {
    
    /// Sync the context with the provided input controller.
    func sync(with controller: KeyboardInputViewController) {
        DispatchQueue.main.async {
            self.syncAfterAsync(with: controller)
        }
    }
    
    /// Sync the ``originalTextDocumentProxy``.
    func syncTextDocumentProxy(with controller: KeyboardInputViewController) {
        if let bundleId = controller.hostBundleId, hostApplicationBundleId != bundleId {
            hostApplicationBundleId = bundleId
        }
        if originalTextDocumentProxy === controller.originalTextDocumentProxy { return }
        originalTextDocumentProxy = controller.originalTextDocumentProxy
    }
    
    /// Sync the ``textInputProxy``.
    func syncTextInputProxy(with controller: KeyboardInputViewController) {
        if textInputProxy === controller.textInputProxy { return }
        DispatchQueue.main.async {
            self.textInputProxy = controller.textInputProxy
        }
    }
}

extension KeyboardContext {

    /// Perform a sync after an async delay.
    func syncAfterAsync(with controller: KeyboardInputViewController) {
        syncTextDocumentProxy(with: controller)
        syncTextInputProxy(with: controller)
        
        if hasDictationKey != controller.hasDictationKey {
            hasDictationKey = controller.hasDictationKey
        }
        
        if hasFullAccess != controller.hasFullAccess {
            hasFullAccess = controller.hasFullAccess
        }
        
        if hostApplicationBundleId != controller.hostBundleId {
            hostApplicationBundleId = controller.hostBundleId
        }
        
        if interfaceOrientation != controller.orientation {
            interfaceOrientation = controller.orientation
            renderVersion &+= 1
        }
        
        if needsInputModeSwitchKey != controller.needsInputModeSwitchKey {
            needsInputModeSwitchKey = controller.needsInputModeSwitchKey
        }
        
        let effectiveKeyboardType = proxyKeyboardTypeOverride ?? textDocumentProxy.keyboardType
        let keyboardPrefersAutocomplete = effectiveKeyboardType?.prefersAutocomplete ?? true
        let returnKeyPrefersAutocomplete = textDocumentProxy.returnKeyType?.prefersAutocomplete ?? true
        let newPrefersAutocomplete = keyboardType.prefersAutocomplete && keyboardPrefersAutocomplete && returnKeyPrefersAutocomplete
        if prefersAutocomplete != newPrefersAutocomplete {
            prefersAutocomplete = newPrefersAutocomplete
        }
        
        if primaryLanguage != controller.primaryLanguage {
            primaryLanguage = controller.primaryLanguage
        }
        
        if screenSize != controller.screenSize {
            screenSize = controller.screenSize
        }
        
        if textInputMode != controller.textInputMode {
            textInputMode = controller.textInputMode
        }

        let resolvedStyle: UIUserInterfaceStyle = {
            if let childStyle = controller.children.first?.overrideUserInterfaceStyle, childStyle != .unspecified {
                return childStyle
            }
            if let viewStyle = controller.viewIfLoaded?.overrideUserInterfaceStyle, viewStyle != .unspecified {
                return viewStyle
            }
            if controller.overrideUserInterfaceStyle != .unspecified {
                return controller.overrideUserInterfaceStyle
            }
            if controller.textDocumentProxy.keyboardAppearance == .dark {
                return .dark
            }
            if controller.textDocumentProxy.keyboardAppearance == .light {
                return .light
            }
            return controller.traitCollection.userInterfaceStyle
        }()
        let targetTraits = UITraitCollection(traitsFrom: [
            controller.traitCollection,
            UITraitCollection(userInterfaceStyle: resolvedStyle)
        ])
        if traitCollection != targetTraits {
            traitCollection = targetTraits
        }
    }

    func syncAfterLayout(with controller: KeyboardInputViewController) {
        syncIsFloating(with: controller)
        if needsInputModeSwitchKey != controller.needsInputModeSwitchKey {
            needsInputModeSwitchKey = controller.needsInputModeSwitchKey
        }
        if let bundleId = controller.hostBundleId, hostApplicationBundleId != bundleId {
            hostApplicationBundleId = bundleId
        }
        if controller.orientation == interfaceOrientation { return }
        sync(with: controller)
    }

    /// Adapt to the width UIKit gives this extension. A narrow Slide Over window uses
    /// the same compact layout as a floating keyboard; no system mode is inferred.
    public func syncIsFloating(
        with controller: KeyboardInputViewController,
        targetWidth: CGFloat? = nil
    ) {
        let width = targetWidth ?? controller.view.bounds.width
        guard width.isFinite, width > 0 else { return }
        // Before the input view is hosted in a window, UIKit initializes controller.view.bounds.width to 320pt.
        // Only infer compact/floating iPad width when an explicit transition targetWidth is supplied or the view is in a window.
        let hasHostedWindow = (targetWidth != nil) || (controller.viewIfLoaded?.window != nil)
        guard hasHostedWindow else { return }
        let isPad = controller.traitCollection.userInterfaceIdiom == .pad || deviceType == .pad
        let usesCompactLayout = isPad && width < 420
        // Avoid publishing unchanged state during layout, which would schedule
        // another SwiftUI render/layout pass even though the width is unchanged.
        let changed = isKeyboardFloating != usesCompactLayout || isKeyboardSplit
        guard changed else { return }
        if isKeyboardFloating != usesCompactLayout {
            isKeyboardFloating = usesCompactLayout
        }
        if isKeyboardSplit {
            isKeyboardSplit = false
        }
        renderVersion &+= 1
    }
}


private extension UIInputViewController {

    var orientation: InterfaceOrientation {
        #if os(iOS) || os(tvOS)
        if let sceneOrientation = view.window?.windowScene?.interfaceOrientation, sceneOrientation != .unknown {
            switch sceneOrientation {
            case .portrait: return .portrait
            case .portraitUpsideDown: return .portraitUpsideDown
            case .landscapeLeft: return .landscapeLeft
            case .landscapeRight: return .landscapeRight
            default: break
            }
        }
        return view.window?.screen.interfaceOrientation ?? .portrait
        #else
        .portrait
        #endif
    }

    var screenSize: CGSize {
        #if os(iOS) || os(tvOS)
        view.window?.screen.bounds.size ?? .zero
        #else
        .zero
        #endif
    }
}
#endif

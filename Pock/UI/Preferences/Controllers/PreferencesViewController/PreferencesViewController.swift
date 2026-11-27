//
//  PreferencesViewController.swift
//  Pock
//
//  Created by Pierluigi Galdi on 02/05/21.
//

import Cocoa
import AppCenterAnalytics

class PreferencesViewController: NSViewController {

	private static let layoutStyles: [LayoutStyle] = [.withControlStrip, .fullWidth]
	private static let presentationModes = PresentationMode.allCases.filter { $0 != .undefined }

	private let layoutStylePopUp = NSPopUpButton(frame: .zero, pullsDown: false)
	private let defaultTouchBarPresentationModePopUp = NSPopUpButton(frame: .zero, pullsDown: false)
	private lazy var launchAtLoginCheckbox = preferenceCheckbox("preferences.general.launch-at-login")
	private lazy var allowBlankTouchBarCheckbox = preferenceCheckbox("preferences.general.allow-blank-touchbar.title")
	private lazy var enableMouseSupportCheckbox = preferenceCheckbox("preferences.cursor-options.enable-mouse-support")
	private lazy var showTrackingAreaCheckbox = preferenceCheckbox("preferences.cursor-options.show-tracking-area")
	private lazy var checkForUpdatesOnceADayCheckbox = preferenceCheckbox("preferences.updates.check-for-updates-once-a-day")
	private lazy var checkForUpdatesNowButton = NSButton(
		title: "general.action.check-for-updates".localized, target: self, action: #selector(checkForUpdates(_:))
	)
	private let checkForUpdatesSpinner = NSProgressIndicator()

	override var title: String? {
		get { "preferences.window.title".localized }
		set { view.window?.title = newValue ?? "" }
	}

	override func loadView() {
		let size = NSSize(width: 540, height: 450)
		let root = NSView(frame: NSRect(origin: .zero, size: size))
		let tabs = NSTabView(frame: .zero)
		tabs.translatesAutoresizingMaskIntoConstraints = false
		tabs.addTabViewItem(makeGeneralTab())
		tabs.addTabViewItem(makeAdvancedTab())
		tabs.selectTabViewItem(at: 0)

		let version = NSTextField(labelWithString: "Pock \(Updater.fullAppVersion)")
		version.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
		version.textColor = .secondaryLabelColor
		version.translatesAutoresizingMaskIntoConstraints = false

		root.addSubview(tabs)
		root.addSubview(version)
		NSLayoutConstraint.activate([
			tabs.topAnchor.constraint(equalTo: root.topAnchor, constant: 12),
			tabs.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 16),
			tabs.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -16),
			version.topAnchor.constraint(equalTo: tabs.bottomAnchor, constant: 8),
			version.leadingAnchor.constraint(equalTo: tabs.leadingAnchor, constant: 4),
			version.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -12)
		])
		view = root
		preferredContentSize = size
	}

	override func viewDidLoad() {
		super.viewDidLoad()
		launchAtLoginCheckbox.state = Preferences[.launchAtLogin] == true ? .on : .off
		allowBlankTouchBarCheckbox.state = Preferences[.allowBlankTouchBar] == true ? .on : .off
		enableMouseSupportCheckbox.state = Preferences[.mouseSupportEnabled] == true ? .on : .off
		showTrackingAreaCheckbox.state = Preferences[.showTrackingArea] == true ? .on : .off
		showTrackingAreaCheckbox.isEnabled = enableMouseSupportCheckbox.state == .on
		checkForUpdatesOnceADayCheckbox.state = Preferences[.checkForUpdatesOnceADay] == true ? .on : .off
		layoutStylePopUp.selectItem(at: Self.layoutStyles.firstIndex(of: Preferences[.layoutStyle]) ?? 0)
		let mode: PresentationMode = Preferences[.userDefinedPresentationMode]
		defaultTouchBarPresentationModePopUp.selectItem(at: Self.presentationModes.firstIndex(
			of: mode == .undefined ? .appWithControlStrip : mode
		) ?? 0)

		if !AppController.shared.isVisible {
			AppController.shared.reload(shouldFetchLatestVersions: false)
		}
	}

	override func viewWillAppear() {
		super.viewWillAppear()
		NSApp.activate(ignoringOtherApps: true)
	}

	override func viewWillDisappear() {
		super.viewWillDisappear()
		NSApp.deactivate()
	}

	// MARK: Layout

	private func makeGeneralTab() -> NSTabViewItem {
		let layoutTitle = "preferences.layout.title".localized
		layoutStylePopUp.addItems(withTitles: Self.layoutStyles.map { $0.title })
		layoutStylePopUp.target = self
		layoutStylePopUp.action = #selector(didChangeLayoutStyle(_:))
		layoutStylePopUp.setAccessibilityLabel(layoutTitle)

		let widgetsButton = NSButton(title: "menu.widgets.manage-widgets".localized, target: self,
		                             action: #selector(openWidgetsManager))
		return makeTab("preferences.general.title", sections: [
			[heading(layoutTitle), layoutStylePopUp, launchAtLoginCheckbox],
			[heading("preferences.double-control.title".localized), detail("preferences.double-control.desc")],
			[widgetsButton]
		])
	}

	private func makeAdvancedTab() -> NSTabViewItem {
		let defaultTitle = "preferences.default-touchbar.shows".localized
		defaultTouchBarPresentationModePopUp.addItems(withTitles: Self.presentationModes.map { $0.title })
		defaultTouchBarPresentationModePopUp.target = self
		defaultTouchBarPresentationModePopUp.action = #selector(didChangeDefaultTouchBarPresentationMode(_:))
		defaultTouchBarPresentationModePopUp.setAccessibilityLabel(defaultTitle)

		checkForUpdatesSpinner.style = .spinning
		checkForUpdatesSpinner.controlSize = .small
		checkForUpdatesSpinner.isIndeterminate = true
		checkForUpdatesSpinner.isDisplayedWhenStopped = false
		let updateRow = NSStackView(views: [checkForUpdatesNowButton, checkForUpdatesSpinner])
		updateRow.orientation = .horizontal
		updateRow.alignment = .centerY
		NSLayoutConstraint.activate([
			checkForUpdatesSpinner.widthAnchor.constraint(equalToConstant: 16),
			checkForUpdatesSpinner.heightAnchor.constraint(equalToConstant: 16)
		])

		return makeTab("menu.advanced", sections: [
			[heading(defaultTitle), defaultTouchBarPresentationModePopUp, detail("preferences.default-touchbar.desc"),
			 allowBlankTouchBarCheckbox, detail("preferences.general.allow-blank-touchbar.desc")],
			[heading("preferences.cursor-options.title".localized), enableMouseSupportCheckbox, showTrackingAreaCheckbox],
			[heading("preferences.updates.title".localized), checkForUpdatesOnceADayCheckbox, updateRow]
		])
	}

	private func makeTab(_ titleKey: String, sections: [[NSView]]) -> NSTabViewItem {
		let tab = NSTabViewItem(identifier: titleKey)
		tab.label = titleKey.localized
		let content = NSView()
		let stack = NSStackView(views: sections.flatMap { $0 })
		stack.orientation = .vertical
		stack.alignment = .leading
		stack.spacing = 7
		stack.translatesAutoresizingMaskIntoConstraints = false
		for section in sections.dropLast() {
			if let last = section.last {
				stack.setCustomSpacing(18, after: last)
			}
		}
		content.addSubview(stack)
		NSLayoutConstraint.activate([
			stack.topAnchor.constraint(equalTo: content.topAnchor, constant: 14),
			stack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
			stack.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -16),
			stack.bottomAnchor.constraint(lessThanOrEqualTo: content.bottomAnchor, constant: -14)
		])
		for row in stack.arrangedSubviews {
			row.trailingAnchor.constraint(lessThanOrEqualTo: stack.trailingAnchor).isActive = true
		}
		tab.view = content
		return tab
	}

	private func heading(_ title: String) -> NSTextField {
		let label = NSTextField(labelWithString: title)
		label.font = .boldSystemFont(ofSize: NSFont.systemFontSize)
		return label
	}

	private func detail(_ key: String) -> NSTextField {
		let label = NSTextField(wrappingLabelWithString: key.localized)
		label.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
		label.textColor = .secondaryLabelColor
		return label
	}

	private func preferenceCheckbox(_ key: String) -> NSButton {
		NSButton(checkboxWithTitle: key.localized, target: self, action: #selector(didChangePreferencesOption(_:)))
	}

	// MARK: Actions

	@objc private func openWidgetsManager() {
		AppController.shared.openController(WidgetsManagerViewController())
	}

	@objc private func didChangeLayoutStyle(_ button: NSPopUpButton) {
		let index = button.indexOfSelectedItem
		guard Self.layoutStyles.indices.contains(index) else { return }
		let style = Self.layoutStyles[index]
		guard Preferences[.layoutStyle] != style else { return }
		Preferences[.layoutStyle] = style.rawValue
		async {
			NotificationCenter.default.post(name: .shouldReloadPock, object: nil)
		}
		Analytics.trackEvent("PreferencesViewController.didChangeLayoutStyle(for:)",
		                     withProperties: ["layoutStyle": style.rawValue])
	}

	@objc private func didChangeDefaultTouchBarPresentationMode(_ button: NSPopUpButton) {
		let index = button.indexOfSelectedItem
		guard Self.presentationModes.indices.contains(index) else { return }
		let mode = Self.presentationModes[index]
		guard Preferences[.userDefinedPresentationMode] != mode else { return }
		Preferences[.userDefinedPresentationMode] = mode.rawValue
		if !AppController.shared.isVisible {
			TouchBarHelper.setPresentationMode(to: mode)
		}
	}

	@objc private func didChangePreferencesOption(_ button: NSButton) {
		let key: Preferences.Keys
		let newValue = button.state == .on
		switch button {
		case launchAtLoginCheckbox: key = .launchAtLogin
		case allowBlankTouchBarCheckbox: key = .allowBlankTouchBar
		case enableMouseSupportCheckbox:
			key = .mouseSupportEnabled
			showTrackingAreaCheckbox.isEnabled = newValue
		case showTrackingAreaCheckbox: key = .showTrackingArea
		case checkForUpdatesOnceADayCheckbox: key = .checkForUpdatesOnceADay
		default: return
		}
		Preferences[key] = newValue
		let shouldReloadPock = key != .launchAtLogin && key != .checkForUpdatesOnceADay
		Analytics.trackEvent("PreferencesViewController.didChangePreferencesOption(for:)", withProperties: [
			key.rawValue: newValue.description,
			"shouldReloadPock": shouldReloadPock.description
		])
		if shouldReloadPock {
			async { NotificationCenter.default.post(name: .shouldReloadPock, object: nil) }
		}
		if key == .checkForUpdatesOnceADay {
			async { NotificationCenter.default.post(name: .shouldEnableAutomaticUpdates, object: nil) }
		}
	}

	// MARK: Updates

	@objc private func checkForUpdates(_ sender: NSButton) {
		checkForUpdatesSpinner.startAnimation(nil)
		sender.isEnabled = false
		sender.title = "general.action.checking".localized
		Analytics.trackEvent("PreferencesViewController.checkForUpdates(_:)")
		AppController.shared.fetchLatestVersions { [weak self] in
			async {
				guard let self = self else { return }
				self.checkForUpdatesSpinner.stopAnimation(nil)
				self.checkForUpdatesNowButton.title = "general.action.check-for-updates".localized
				self.checkForUpdatesNowButton.isEnabled = true
				let latest = Updater.cachedLatestReleases?.core
				let newVersion = latest.flatMap { $0.name.isGreatherThan(Updater.fullAppVersion) ? $0 : nil }
				self.showUpdateAlert(for: newVersion)
			}
		}
	}

	private func showUpdateAlert(for version: Version?) {
		guard let window = view.window else { return }
		let currentVersion = Updater.fullAppVersion
		let alert = NSAlert()
		alert.alertStyle = .informational
		if let newVersion = version {
			alert.messageText = "preferences.updates.new-version-available.title".localized
			alert.informativeText = "preferences.updates.new-version-available.message".localized(currentVersion, newVersion.name)
			alert.addButton(withTitle: "general.action.update".localized)
			alert.addButton(withTitle: "general.action.later".localized)
			alert.beginSheetModal(for: window) { response in
				guard response == .alertFirstButtonReturn else { return }
				AppController.shared.openWebsite(newVersion.link)
			}
			Analytics.trackEvent("PreferencesViewController.showUpdateAlert(for:)",
			                     withProperties: ["newVersion": newVersion.name])
		} else {
			alert.messageText = "preferences.updates.already-on-latest-version.title".localized(currentVersion)
			alert.informativeText = "preferences.updates.already-on-latest-version.message".localized
			alert.addButton(withTitle: "general.action.close".localized)
			alert.beginSheetModal(for: window, completionHandler: nil)
		}
	}
}

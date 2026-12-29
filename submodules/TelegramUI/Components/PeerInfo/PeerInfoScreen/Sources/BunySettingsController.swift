import Foundation
import UIKit
import Display
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import ItemListUI
import AccountContext
import TelegramUIPreferences

private struct BunySettingsState {
    let ghostModeEnabled: Bool
    let nftVisualEnabled: Bool
    let localGifts: [BunyLocalGift]
    let hasLocalGiftsError: Bool
}

private enum BunySettingsSection: Int32 {
    case settings
    case gifts
}

private enum BunySettingsEntry: ItemListNodeEntry {
    case settingsHeader
    case ghostMode(Bool)
    case nftVisual(Bool)
    case giftsHeader
    case addGift
    case gift(Int, BunyLocalGift)
    case localGiftsError

    var section: ItemListSectionId {
        switch self {
        case .settingsHeader, .ghostMode, .nftVisual:
            return BunySettingsSection.settings.rawValue
        case .giftsHeader, .addGift, .gift, .localGiftsError:
            return BunySettingsSection.gifts.rawValue
        }
    }

    var stableId: Int {
        switch self {
        case .settingsHeader:
            return 0
        case .ghostMode:
            return 1
        case .nftVisual:
            return 2
        case .giftsHeader:
            return 10
        case .addGift:
            return 11
        case let .gift(index, _):
            return 100 + index
        case .localGiftsError:
            return 12
        }
    }

    static func == (lhs: BunySettingsEntry, rhs: BunySettingsEntry) -> Bool {
        switch (lhs, rhs) {
        case (.settingsHeader, .settingsHeader), (.giftsHeader, .giftsHeader), (.addGift, .addGift), (.localGiftsError, .localGiftsError):
            return true
        case let (.ghostMode(lhsValue), .ghostMode(rhsValue)):
            return lhsValue == rhsValue
        case let (.nftVisual(lhsValue), .nftVisual(rhsValue)):
            return lhsValue == rhsValue
        case let (.gift(lhsIndex, lhsGift), .gift(rhsIndex, rhsGift)):
            return lhsIndex == rhsIndex && lhsGift == rhsGift
        default:
            return false
        }
    }

    static func < (lhs: BunySettingsEntry, rhs: BunySettingsEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! BunySettingsActions
        switch self {
        case .settingsHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "Только в этом приложении — без изменений на серверах Telegram", sectionId: self.section)
        case let .ghostMode(value):
            return ItemListSwitchItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: "Режим призрака",
                value: value,
                sectionId: self.section,
                style: .blocks,
                updated: { value in
                    arguments.setGhostMode(value)
                }
            )
        case let .nftVisual(value):
            return ItemListSwitchItem(
                presentationData: presentationData,
                systemStyle: .glass,
                title: "Визуал NFT в профилях",
                value: value,
                sectionId: self.section,
                style: .blocks,
                updated: { value in
                    arguments.setNFTVisual(value)
                }
            )
        case .giftsHeader:
            return ItemListSectionHeaderItem(presentationData: presentationData, text: "Локальные подарки — только на этом устройстве", sectionId: self.section)
        case .addGift:
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: "Добавить подарок", kind: .generic, alignment: .natural, sectionId: self.section, style: .blocks, action: {
                arguments.addGift()
            })
        case let .gift(_, gift):
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: gift.name, kind: .generic, alignment: .natural, sectionId: self.section, style: .blocks, action: {
                arguments.confirmRemove(gift)
            })
        case .localGiftsError:
            return ItemListActionItem(presentationData: presentationData, systemStyle: .glass, title: "Не удалось загрузить подарки — повторить", kind: .destructive, alignment: .natural, sectionId: self.section, style: .blocks, action: {
                arguments.reload()
            })
        }
    }
}

private func bunySettingsEntries(state: BunySettingsState) -> [BunySettingsEntry] {
    var entries: [BunySettingsEntry] = [
        .settingsHeader,
        .ghostMode(state.ghostModeEnabled),
        .nftVisual(state.nftVisualEnabled),
        .giftsHeader,
        .addGift
    ]
    if state.hasLocalGiftsError {
        entries.append(.localGiftsError)
    } else {
        entries.append(contentsOf: state.localGifts.enumerated().map { index, gift in
            .gift(index, gift)
        })
    }
    return entries
}

private final class BunySettingsActions: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    private let context: AccountContext
    private let peerId: Int64
    private let statePromise: ValuePromise<BunySettingsState>
    private let updated: () -> Void
    weak var controller: ViewController?
    private var pendingGiftName: String?

    init(context: AccountContext, peerId: Int64, statePromise: ValuePromise<BunySettingsState>, updated: @escaping () -> Void) {
        self.context = context
        self.peerId = peerId
        self.statePromise = statePromise
        self.updated = updated
    }

    func reload() {
        let localGifts: [BunyLocalGift]
        let hasLocalGiftsError: Bool
        do {
            localGifts = try BunySettings.localGifts(peerId: self.peerId)
            hasLocalGiftsError = false
        } catch {
            NSLog("BunyGram local gift load failed: %@", error.localizedDescription)
            localGifts = []
            hasLocalGiftsError = true
        }
        self.statePromise.set(BunySettingsState(
            ghostModeEnabled: BunySettings.ghostModeEnabled,
            nftVisualEnabled: BunySettings.nftVisualEnabled,
            localGifts: localGifts,
            hasLocalGiftsError: hasLocalGiftsError
        ))
    }

    func setGhostMode(_ value: Bool) {
        BunySettings.ghostModeEnabled = value
        self.reload()
        self.updated()
    }

    func setNFTVisual(_ value: Bool) {
        BunySettings.nftVisualEnabled = value
        self.reload()
        self.updated()
    }

    func addGift() {
        guard let controller = self.controller else {
            return
        }
        let alert = UIAlertController(title: "Новый локальный подарок", message: "Укажите название. Подарок не отправляется в Telegram.", preferredStyle: .alert)
        alert.addTextField { textField in
            textField.placeholder = "Название"
            textField.returnKeyType = .done
        }
        alert.addAction(UIAlertAction(title: self.context.sharedContext.currentPresentationData.with({ $0 }).strings.Common_Cancel, style: .cancel))
        alert.addAction(UIAlertAction(title: "Выбрать изображение", style: .default, handler: { [weak self, weak alert] _ in
            guard let self else {
                return
            }
            guard let name = alert?.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty else {
                DispatchQueue.main.async {
                    self.presentError("Введите название подарка.")
                }
                return
            }
            DispatchQueue.main.async {
                self.presentImagePicker(for: name)
            }
        }))
        controller.present(alert, animated: true)
    }

    func confirmRemove(_ gift: BunyLocalGift) {
        guard let controller = self.controller else {
            return
        }
        let alert = UIAlertController(title: "Удалить локальный подарок?", message: gift.name, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: self.context.sharedContext.currentPresentationData.with({ $0 }).strings.Common_Cancel, style: .cancel))
        alert.addAction(UIAlertAction(title: "Удалить", style: .destructive, handler: { [weak self] _ in
            self?.removeGift(gift)
        }))
        controller.present(alert, animated: true)
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        self.pendingGiftName = nil
        picker.dismiss(animated: true)
    }

    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        guard let image = info[.originalImage] as? UIImage, let name = self.pendingGiftName else {
            self.pendingGiftName = nil
            picker.dismiss(animated: true) { [weak self] in
                self?.presentError("Не удалось прочитать выбранное изображение.")
            }
            return
        }
        self.pendingGiftName = nil
        picker.dismiss(animated: true) { [weak self] in
            self?.saveGift(name: name, image: image)
        }
    }

    private func presentImagePicker(for name: String) {
        guard UIImagePickerController.isSourceTypeAvailable(.photoLibrary) else {
            self.presentError("Выбор изображений недоступен на этом устройстве.")
            return
        }
        guard let controller = self.controller else {
            return
        }
        let picker = UIImagePickerController()
        picker.sourceType = .photoLibrary
        picker.delegate = self
        self.pendingGiftName = name
        if let popover = picker.popoverPresentationController {
            popover.sourceView = controller.view
            popover.sourceRect = CGRect(x: controller.view.bounds.midX, y: controller.view.bounds.midY, width: 1.0, height: 1.0)
        }
        controller.present(picker, animated: true)
    }

    private func saveGift(name: String, image: UIImage) {
        guard image.size.width > 0.0, image.size.height > 0.0 else {
            self.presentError("Выбранное изображение пустое.")
            return
        }
        let maxDimension: CGFloat = 1024.0
        let scale = min(1.0, maxDimension / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        let resizedImage = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        guard let imageData = resizedImage.jpegData(compressionQuality: 0.82) else {
            self.presentError("Не удалось подготовить изображение.")
            return
        }

        let gift = BunyLocalGift(name: name)
        do {
            let directory = try BunySettings.localGiftImagesDirectory()
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let imageURL = try BunySettings.localGiftImageURL(id: gift.id)
            try imageData.write(to: imageURL, options: .atomic)
            do {
                try BunySettings.addLocalGift(peerId: self.peerId, gift: gift)
            } catch {
                do {
                    try FileManager.default.removeItem(at: imageURL)
                } catch {
                    NSLog("BunyGram orphaned local gift image could not be removed: %@", error.localizedDescription)
                }
                throw error
            }
            self.reload()
            self.updated()
        } catch {
            self.presentError("Не удалось сохранить локальный подарок: \(error.localizedDescription)")
        }
    }

    private func removeGift(_ gift: BunyLocalGift) {
        let removedGift: BunyLocalGift?
        do {
            removedGift = try BunySettings.removeLocalGift(id: gift.id, peerId: self.peerId)
        } catch {
            self.presentError("Не удалось удалить локальный подарок: \(error.localizedDescription)")
            return
        }
        self.reload()
        self.updated()
        guard let removedGift else {
            return
        }
        do {
            let imageURL = try BunySettings.localGiftImageURL(id: removedGift.id)
            if FileManager.default.fileExists(atPath: imageURL.path) {
                try FileManager.default.removeItem(at: imageURL)
            }
        } catch {
            self.presentError("Подарок удален, но его изображение не удалось удалить: \(error.localizedDescription)")
        }
    }

    private func presentError(_ message: String) {
        guard let controller = self.controller else {
            return
        }
        let alert = UIAlertController(title: "Ошибка", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: self.context.sharedContext.currentPresentationData.with({ $0 }).strings.Common_OK, style: .default))
        controller.present(alert, animated: true)
    }
}

func bunySettingsController(context: AccountContext, updated: @escaping () -> Void) -> ViewController {
    let initialState = BunySettingsState(
        ghostModeEnabled: BunySettings.ghostModeEnabled,
        nftVisualEnabled: BunySettings.nftVisualEnabled,
        localGifts: [],
        hasLocalGiftsError: false
    )
    let statePromise = ValuePromise(initialState)
    let actions = BunySettingsActions(context: context, peerId: context.account.peerId.toInt64(), statePromise: statePromise, updated: updated)
    actions.reload()

    let signal = combineLatest(context.sharedContext.presentationData, statePromise.get())
    |> deliverOnMainQueue
    |> map { presentationData, state -> (ItemListControllerState, (ItemListNodeState, Any)) in
        let itemListPresentationData = ItemListPresentationData(presentationData)
        let controllerState = ItemListControllerState(
            presentationData: itemListPresentationData,
            title: .text("Функции Buny"),
            leftNavigationButton: nil,
            rightNavigationButton: nil,
            backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back),
            animateChanges: true
        )
        let listState = ItemListNodeState(presentationData: itemListPresentationData, entries: bunySettingsEntries(state: state), style: .blocks, animateChanges: true)
        return (controllerState, (listState, actions))
    }

    let controller = ItemListController(context: context, state: signal)
    actions.controller = controller
    return controller
}

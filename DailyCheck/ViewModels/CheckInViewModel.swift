//
//  CheckInViewModel.swift
//  DailyCheck
//
//  Created by neda khalajnejad on 2026-11-16.
//

import Foundation
import Observation
@Observable
final class CheckInViewModel {
    private(set) var lastCheckIn: Date?
    private(set) var deadlineMinutes: Int
    private(set) var userID: String?
    private(set) var contacts: [String]
    private(set) var userName: String
    private let defaults = UserDefaults.standard
    private(set) var currentDate = Date()
    
    init() {
        let store = UserDefaults.standard
        let saved = store.double(forKey: Keys.lastCheckIn)
        lastCheckIn = saved == 0 ? nil : Date(timeIntervalSince1970: saved)
        deadlineMinutes = store.object(forKey: Keys.deadlineMinutes) as? Int ?? 20 * 60
        contacts = store.stringArray(forKey: Keys.contacts) ?? []
        userName = store.string(forKey: Keys.userName) ?? ""
    }
    
    // MARK: - For the views
    // 1200 -> "20:00"
    var deadlineText: String {
        String(format: "%02d:%02d", deadlineMinutes / 60, deadlineMinutes % 60)
    }
    // The DatePicker needs a Date: today at the deadline time.
    var deadlineDate: Date {
        Calendar.current.date(
            bySettingHour: deadlineMinutes / 60,
            minute: deadlineMinutes % 60,
            second: 0,
            of: Date()
        ) ?? Date()
    }
    
    // True if the last check-in was today.
    var hasCheckedInToday: Bool {
        guard let lastCheckIn else { return false }
        return Calendar.current.isDate(lastCheckIn, inSameDayAs: currentDate)
    }
     
    // True if nobody would get an alert.
    var hasNoContacts: Bool {
        contacts.isEmpty
    }
    
    // True for a new user: no name and no contacts yet.
    var needsSetup: Bool {
        userName.isEmpty && contacts.isEmpty
    }
    // "Good morning, Neda"
    var greeting: String {
        let hour = Calendar.current.component(.hour, from: currentDate)
        let part: String
        switch hour {
        case 5..<12: part = "Good morning"
        case 12..<18: part = "Good afternoon"
        default: part = "Good evening"
        }
        return userName.isEmpty ? part : "\(part), \(userName)"
    }

    // "Today at 16:58", "Yesterday at 09:10" or "7 Dec at 16:58"
    var lastCheckInText: String {
        guard let lastCheckIn else { return "Not yet" }
        let time = lastCheckIn.formatted(date: .omitted, time: .shortened)
        let calendar = Calendar.current
        if calendar.isDateInToday(lastCheckIn) { return "Today at \(time)" }
        if calendar.isDateInYesterday(lastCheckIn) { return "Yesterday at \(time)" }
        return lastCheckIn.formatted(.dateTime.day().month()) + " at \(time)"
    }

    // "1 contact" or "2 contacts"
    var contactsText: String {
        contacts.count == 1 ? "1 contact" : "\(contacts.count) contacts"
    }


    // A simple check. Not perfect, just enough to catch typos.
    func isValidEmail(_ text: String) -> Bool {
        text.contains("@") && text.contains(".")
    }

    // MARK: - User actions
    func checkIn() {
        let now = Date()
        lastCheckIn = now
        currentDate = now
        defaults.set(now.timeIntervalSince1970, forKey: Keys.lastCheckIn)
        rescheduleReminders()
        Task { await uploadCheckIn(at: now) }
    }
    
    func updateDeadline(from date: Date) {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        deadlineMinutes = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        defaults.set(deadlineMinutes, forKey: Keys.deadlineMinutes)
        rescheduleReminders()
        Task {
            await uploadDeadlineMinutes()
            await uploadNextDeadline()
        }

    }
    
    func setUp() async {
        do {
            userID = try await AuthService.signInIfNeeded()
            print("Signed in with uid: \(userID ?? "none")")
            await syncContacts()
            await syncLastCheckIn()
            await syncDeadline()
            await syncName()
        } catch {
            print("Sign-in failed: \(error)")
        }

        // New users are asked after setup instead.
        if !needsSetup {
            await NotificationManager.requestPermission()
        }
        rescheduleReminders()
    }
    
    // Called every time the app comes back on screen.
    func refresh() {
        currentDate = Date()
        rescheduleReminders()
    }

    // MARK: - Contacts
    
    func addContact(_ text: String) {
        let email = text.trimmingCharacters(in: .whitespaces).lowercased()
        guard !email.isEmpty, !contacts.contains(email), contacts.count < 3 else { return }
        
        contacts.append(email)
        saveContacts()
    }
    
    func removeContacts(_ emails: [String]) {
        contacts.removeAll { emails.contains($0) }
        saveContacts()
    }
    
    private func saveContacts() {
        defaults.set(contacts, forKey: Keys.contacts)
        Task { await uploadContacts() }
    }
    
    
    // MARK: - Name

    func updateName(_ text: String) {
        let name = text.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }

        userName = name
        defaults.set(name, forKey: Keys.userName)
        Task { await uploadName() }
    }
    
    // MARK: - Setup

    func completeSetup(name: String, contact: String, deadline: Date) {
        updateName(name)
        addContact(contact)
        updateDeadline(from: deadline)
        Task {
            await NotificationManager.requestPermission()
            rescheduleReminders()
        }
    }

    // MARK: - Delete data

    func deleteMyData() async {
        guard let userID else { return }

        do {
            try await FirestoreService.deleteUser(userID: userID)
            try AuthService.signOut()
        } catch {
            print("Deleting data failed: \(error)")
            return
        }

        resetLocalData()

        do {
            self.userID = try await AuthService.signInIfNeeded()
        } catch {
            print("Sign-in after delete failed: \(error)")
        }
    }

    private func resetLocalData() {
        defaults.removeObject(forKey: Keys.lastCheckIn)
        defaults.removeObject(forKey: Keys.deadlineMinutes)
        defaults.removeObject(forKey: Keys.contacts)
        defaults.removeObject(forKey: Keys.userName)

        lastCheckIn = nil
        deadlineMinutes = 20 * 60
        contacts = []
        userName = ""
        rescheduleReminders()
    }
    
    // MARK: - Firestore
    
    private func uploadCheckIn(at date: Date) async {
        guard let userID else {
            print("No user yet, check-in not uploaded")
            return
        }
        do {
            try await FirestoreService.saveCheckIn(
                userID: userID,
                checkIn: date,
                nextDeadline: nextDeadline()
            )
            print("Check-in saved to Firestore")
        } catch {
            print("Saving check-in failed: \(error)")
        }
    }
    
    private func uploadContacts() async {
        guard let userID else { return }
        
        do {
            try await FirestoreService.saveContacts(userID: userID, contacts: contacts)
            print("Contacts saved to Firestore")
        } catch {
            print("Saving contacts failed: \(error)")
        }
    }
    
    // New install: the phone is empty, so get the contacts back from the server.
    // Otherwise the phone is the newest copy, so send it up.
    private func syncContacts() async {
        guard let userID else { return }
        
        if contacts.isEmpty {
            do {
                contacts = try await FirestoreService.loadContacts(userID: userID)
                defaults.set(contacts, forKey: Keys.contacts)
            } catch {
                print("Loading contacts failed: \(error)")
            }
        } else {
            await uploadContacts()
        }
    }
    
    // If she has not checked in today and today's deadline is still ahead: today.
    // Otherwise: tomorrow.
    private func nextDeadline() -> Date {
        let calendar = Calendar.current
        let now = Date()
        let todayDeadline = deadlineDate

        if !hasCheckedInToday && todayDeadline > now {
            return todayDeadline
        }
        return calendar.date(byAdding: .day, value: 1, to: todayDeadline) ?? todayDeadline
    }
    
    private func uploadNextDeadline() async {
        guard let userID, lastCheckIn != nil else { return }

        do {
            try await FirestoreService.saveNextDeadline(userID: userID, nextDeadline: nextDeadline())
            print("Next deadline saved to Firestore")
        } catch {
            print("Saving next deadline failed: \(error)")
        }
    }
    
    private func uploadDeadlineMinutes() async {
        guard let userID else { return }

        do {
            try await FirestoreService.saveDeadlineMinutes(userID: userID, deadlineMinutes: deadlineMinutes)
            print("Deadline setting saved to Firestore")
        } catch {
            print("Saving deadline setting failed: \(error)")
        }
    }

    // New install: no deadline on the phone, so get it back from the server.
    // Otherwise the phone is the newest copy, so send it up.
    private func syncDeadline() async {
        guard let userID else { return }

        if defaults.object(forKey: Keys.deadlineMinutes) == nil {
            do {
                if let saved = try await FirestoreService.loadDeadlineMinutes(userID: userID) {
                    deadlineMinutes = saved
                    defaults.set(saved, forKey: Keys.deadlineMinutes)
                    rescheduleReminders()
                }
            } catch {
                print("Loading deadline setting failed: \(error)")
            }
        } else {
            await uploadDeadlineMinutes()
        }
    }

    // New install: no check-in on the phone, so get it back from the server.
    private func syncLastCheckIn() async {
        guard let userID, lastCheckIn == nil else { return }

        do {
            if let saved = try await FirestoreService.loadLastCheckIn(userID: userID) {
                lastCheckIn = saved
                defaults.set(saved.timeIntervalSince1970, forKey: Keys.lastCheckIn)
                rescheduleReminders()
            }
        } catch {
            print("Loading last check-in failed: \(error)")
        }
    }

    private func uploadName() async {
        guard let userID else { return }

        do {
            try await FirestoreService.saveName(userID: userID, name: userName)
            print("Name saved to Firestore")
        } catch {
            print("Saving name failed: \(error)")
        }
    }

    // New install: no name on the phone, so get it back from the server.
    // Otherwise the phone is the newest copy, so send it up.
    private func syncName() async {
        guard let userID else { return }

        if userName.isEmpty {
            do {
                if let saved = try await FirestoreService.loadName(userID: userID) {
                    userName = saved
                    defaults.set(saved, forKey: Keys.userName)
                }
            } catch {
                print("Loading name failed: \(error)")
            }
        } else {
            await uploadName()
        }
    }

    // MARK: - Reminders
    
    private func rescheduleReminders() {
        NotificationManager.scheduleReminders(deadlineMinutes: deadlineMinutes, lastCheckIn: lastCheckIn)
    }
    
    
    // MARK: - Keys
    private enum Keys {
        static let lastCheckIn = "lastCheckIn"
        static let deadlineMinutes = "deadlineMinutes"
        static let contacts = "contacts"
        static let userName = "userName"
    }
}

//
//  ContentView.swift
//  DailyCheck
//
//  Created by neda khalajnejad on 2026-11-13.
//

import SwiftUI

struct ContentView: View {
    
    @State private var viewModel = CheckInViewModel()
    
    
    var body: some View {
        NavigationStack{
            VStack(spacing: 24){
                Text("Daily Check")
                    .font(.largeTitle.bold())
                Button {
                    viewModel.checkIn()
                } label: {
                    VStack(spacing: 8) {
                        if viewModel.hasCheckedInToday {
                            Image(systemName: "checkmark")
                                .font(.largeTitle.bold())
                            Text("Done for today")
                        } else {
                            Text("I'm okay")
                        }
                    }
                    .font(.title2.bold())
                    .foregroundStyle(viewModel.hasCheckedInToday ? Color.green : Color.white)
                    .frame(width: 200, height: 200)
                    .background(
                        Circle().fill(viewModel.hasCheckedInToday ? Color.green.opacity(0.15) : Color.green)
                    )
                }
                .buttonStyle(.plain)
                .animation(.easeInOut, value: viewModel.hasCheckedInToday)
                if let lastCheckIn = viewModel.lastCheckIn {
                    Text("Last check-in: \(lastCheckIn.formatted(date: .abbreviated, time: .shortened))")
                        .foregroundStyle(.secondary)
                }else{
                    Text("No check-in yet")
                        .foregroundStyle(.secondary)
                }
                Text(viewModel.hasCheckedInToday
                     ? "See you tomorrow before \(viewModel.deadlineText)"
                     : "Check in before \(viewModel.deadlineText)")
                    .font(.headline)
            }
            .padding()
            .toolbar {
                NavigationLink {
                    SettingsView(viewModel: viewModel)
                } label: {
                    Image(systemName: "gearshape")
                }
            }
            .task {
                await viewModel.setUp()
            }
        }
        
    }
}



#Preview {
    ContentView()
}

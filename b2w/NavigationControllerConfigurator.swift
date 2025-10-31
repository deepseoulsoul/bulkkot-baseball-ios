//
//  NavigationControllerConfigurator.swift
//  b2w
//
//  Created by Claude Code
//  Purpose: 스와이프 제스처 활성화를 위한 UIViewControllerRepresentable
//

import SwiftUI

struct NavigationControllerConfigurator: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController {
        UIViewController()
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
        DispatchQueue.main.async {
            if let navigationController = uiViewController.navigationController {
                navigationController.interactivePopGestureRecognizer?.isEnabled = true
                navigationController.interactivePopGestureRecognizer?.delegate = nil
            }
        }
    }
}

import UIKit
import UserNotifications

@main
final class AppDelegate: UIResponder, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    var window: UIWindow?

    var root: WebBridgeViewController? { window?.rootViewController as? WebBridgeViewController }

    func application(_ application:UIApplication,didFinishLaunchingWithOptions launchOptions:[UIApplication.LaunchOptionsKey:Any]?=nil)->Bool {
        UNUserNotificationCenter.current().delegate=self
        DynamicIslandManager.shared.registerBackgroundRefresh()
        let w=UIWindow(frame:UIScreen.main.bounds)
        let vc=WebBridgeViewController()
        w.rootViewController=vc
        w.makeKeyAndVisible()
        window=w
        Task { await DynamicIslandManager.shared.refreshExistingFromDisk() }
        return true
    }

    func applicationDidBecomeActive(_ application:UIApplication) {
        root?.refreshSmartStateFromNative()
        Task { await DynamicIslandManager.shared.refreshExistingFromDisk() }
    }

    func application(_ app:UIApplication,open url:URL,options:[UIApplication.OpenURLOptionsKey:Any]=[:])->Bool {
        guard url.scheme=="hendi" else{return false}
        if url.host=="plan" {
            let id=url.path.trimmingCharacters(in:CharacterSet(charactersIn:"/")).removingPercentEncoding ?? ""
            if !id.isEmpty { root?.openPlan(id) }
        }
        return true
    }

    func userNotificationCenter(_ center:UNUserNotificationCenter,willPresent notification:UNNotification,withCompletionHandler completionHandler:@escaping(UNNotificationPresentationOptions)->Void) {
        completionHandler([.banner,.sound])
    }

    func userNotificationCenter(_ center:UNUserNotificationCenter,didReceive response:UNNotificationResponse,withCompletionHandler completionHandler:@escaping()->Void) {
        if let id=response.notification.request.content.userInfo["planId"] as? String,!id.isEmpty { root?.openPlan(id) }
        completionHandler()
    }
}

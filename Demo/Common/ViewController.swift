//
//  ViewController.swift
//  OAuthSwift
//
//  Created by Dongri Jin on 6/21/14.
//  Copyright (c) 2014 Dongri Jin. All rights reserved.
//

import OAuthSwift

#if os(iOS)
import UIKit
import SafariServices
#elseif os(OSX)
import AppKit
#endif

class ViewController: OAuthViewController {
    // oauth swift object (retain)
    var oauthswift: OAuthSwift?
    
    var currentParameters = [String: String]()
    let formData = Semaphore<FormViewControllerData>()
    
    // alerts waiting for the displayed one to be closed
    var pendingAlerts = [Alert]()
    var isShowingAlert = false
    
    // the services which are signed in, see restoreSessions() and didSignIn()
    var sessions = [String: Session]()
    // the service of the form, and the one of the last test request
    var currentService: String?
    var testedService: String?
    // true when the callback of the started sign-in was received
    var didReceiveCallback = false
    var callbackObserver: NSObjectProtocol?
    #if os(iOS)
    weak var serviceViewController: FormViewController?
    #endif
    
    // the list of services
    #if os(iOS)
    weak var servicesTableView: UITableView?
    #elseif os(OSX)
    weak var servicesTableView: NSTableView?
    #endif
    
    lazy var internalWebViewController: WebViewController = {
        let controller = WebViewController()
        #if os(OSX)
        controller.view = NSView(frame: NSRect(x:0, y:0, width: 450, height: 500)) // needed if no nib or not loaded from storyboard
        #elseif os(iOS)
        controller.view = UIView(frame: UIScreen.main.bounds) // needed if no nib or not loaded from storyboard
        #endif
        controller.delegate = self
        controller.viewDidLoad() // allow WebViewController to use this ViewController as parent to be presented
        return controller
    }()
    
}

extension ViewController: OAuthWebViewControllerDelegate {
    #if os(iOS) || os(tvOS)
    
    func oauthWebViewControllerDidPresent() {
        
    }
    func oauthWebViewControllerDidDismiss() {
        
    }
    #endif
    
    func oauthWebViewControllerWillAppear() {
        
    }
    func oauthWebViewControllerDidAppear() {
        
    }
    func oauthWebViewControllerWillDisappear() {
        
    }
    func oauthWebViewControllerDidDisappear() {
        // Ensure all listeners are removed if presented web view close
        oauthswift?.cancel()
        // Back on the screen of the service. If a callback was received the sign-in goes on, and its end comes next.
        if !self.didReceiveCallback {
            self.endSignIn()
        }
    }
}

extension ViewController {
    
    // MARK: - do authentification
    #if os(iOS)
    /// Display the screen of a service: its session if it is signed in, and what is needed to sign in.
    func showService(_ service: String) {
        guard let parameters = services[service] else {
            showAlertView(title: "Miss configuration", message: "\(service) not configured")
            return
        }
        self.currentParameters = parameters
        self.currentService = service
        let controller = FormViewController(service: service, viewController: self)
        controller.delegate = self
        self.serviceViewController = controller
        self.navigationController?.pushViewController(controller, animated: true)
    }
    #elseif os(OSX)
    func doAuthService(service: String) {
        
        // Check parameters
        guard var parameters = services[service] else {
            showAlertView(title: "Miss configuration", message: "\(service) not configured")
            return
        }
        self.currentParameters = parameters
        self.currentService = service
        
        // Ask to user by showing form from storyboards
        self.formData.data = nil
        Queue.main.async { [unowned self] in
            self.performSegue(withIdentifier: Storyboards.Main.formSegue, sender: self)
            // see prepare for segue
        }
        // Wait for result
        guard let data = formData.waitData() else {
            // Cancel
            return
        }
        
        parameters["consumerKey"] = data.key
        parameters["consumerSecret"] = data.secret
        
        if !Services.isConfigured(parameters) { // no key
            let message = "\(service) is not configured. Enter its key and its secret, or fill them into the configuration file \(self.confPath)"
            print(message)
            Queue.main.async { [unowned self] in
                self.showAlertView(title: "Key and secret must not be empty", message: message)
            }
        }
        
        parameters["name"] = service

        // The form is waited for on a background queue, but the authorization uses the user interface
        // (web view, safari controller, ...): it must be started on the main thread.
        let serviceParameters = parameters
        Queue.main.async { [unowned self] in
            self.doOAuth(service: service, parameters: serviceParameters)
        }
    }
    #endif

    func doOAuth(service: String, parameters: [String: String]) {
        switch service {
        case "Imgur" :
            doOAuthImgur(parameters)
        case "500px" :
            doOAuth500px(parameters)
        case "Spotify" :
            doOAuthSpotify(parameters)
        case "Twitter":
            doOAuthTwitter(parameters)
        case "Flickr":
            doOAuthFlickr(parameters)
        case "Github":
            doOAuthGithub(parameters)
        case "Instagram":
            doOAuthInstagram(parameters)
        case "Foursquare":
            doOAuthFoursquare(parameters)
        case "Fitbit":
            doOAuthFitbit(parameters)
        case "Fitbit2":
            doOAuthFitbit2(parameters)
        case "Withings":
            doOAuthWithings(parameters)
        case "Withings2":
            doOAuthWithings2(parameters)
        case "Linkedin":
            doOAuthLinkedin(parameters)
        case "Linkedin2":
            doOAuthLinkedin2(parameters)
        case "Dropbox":
            doOAuthDropbox(parameters)
        case "Dribbble":
            doOAuthDribbble(parameters)
        case "Salesforce":
            doOAuthSalesforce(parameters)
        case "BitBucket":
            doOAuthBitBucket(parameters)
        case "GoogleDrive":
            doOAuthGoogle(parameters)
        case "Smugmug":
            doOAuthSmugmug(parameters)
        case "Intuit":
            doOAuthIntuit(parameters)
        case "Zaim":
            doOAuthZaim(parameters)
        case "Tumblr":
            doOAuthTumblr(parameters)
        case "Slack":
            doOAuthSlack(parameters)
        case "Uber":
            doOAuthUber(parameters)
        case "Gitter":
            doOAuthGitter(parameters)
        case "Facebook":
            doOAuthFacebook(parameters)
        case "Hatena":
            doOAuthHatena(parameters)
        case "Trello":
            doOAuthTrello(parameters)
        case "Buffer":
            doOAuthBuffer(parameters)
        case "Goodreads":
            doOAuthGoodreads(parameters)
        case "Typetalk":
            doOAuthTypetalk(parameters)
        case "SoundCloud":
            doOAuthSoundCloud(parameters)
        case "Wordpress":
            doOAuthWordpress(parameters)
        case "Digu":
            doOAuthDigu(parameters)
        case "Noun":
            doOAuthNoun(parameters)
        case "Lyft":
            doOAuthLyft(parameters)
        case "Twitch":
            doOAuthTwitch(parameters)
        case "Reddit":
            doOauthReddit(parameters)
        case _ where service.hasSuffix("DPoP"):
            // "DPoP" or any name which ends with it, to configure many servers: "Okta DPoP", "Keycloak DPoP", ...
            doOAuthDPoP(parameters)
        default:
            print("\(service) not implemented")
            self.showAlertView(title: "Not implemented", message: "\(service) not implemented")
        }
    }
    
    // MARK: 500px
    func doOAuth500px(_ serviceParameters: [String:String]){
        let oauthswift = OAuth1Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            requestTokenUrl: "https://api.500px.com/v1/oauth/request_token",
            authorizeUrl:"https://api.500px.com/v1/oauth/authorize",
            accessTokenUrl:"https://api.500px.com/v1/oauth/access_token"
        )
        
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "oauth-swift://oauth-callback/500px")!) { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    
    // MARK: Spotify
    func doOAuthSpotify(_ serviceParameters: [String:String]){
        let oauthswift = OAuth2Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            authorizeUrl:   "https://accounts.spotify.com/en/authorize",
            accessTokenUrl: "https://accounts.spotify.com/api/token",
            responseType:   "code"
        )
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let state = generateState(withLength: 20)
        
        let _ = oauthswift.authorize(
            withCallbackURL: URL(string: "oauth-swift://oauth-callback/spotify")!,
            scope: "user-library-modify",
            state: state) { result in
                switch result {
                case .success(let (credential, _, _)):
                    self.didSignIn(name: serviceParameters["name"], credential: credential)
                case .failure(let error):
                    self.showErrorAlert(name: serviceParameters["name"], error: error)
                }
        }
    }
    
    // MARK: Imgur
    func doOAuthImgur(_ serviceParameters: [String:String]){
        let oauthswift = OAuth2Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            authorizeUrl:   "https://api.imgur.com/oauth2/authorize",
            accessTokenUrl: "https://api.imgur.com/oauth2/token",
            responseType:   "token"
        )
        self.oauthswift = oauthswift
        oauthswift.encodeCallbackURL = true
        oauthswift.encodeCallbackURLQuery = false
        oauthswift.authorizeURLHandler = getURLHandler()
        let state = generateState(withLength: 20)
        
        let _ = oauthswift.authorize(
            withCallbackURL: URL(string: "oauth-swift://oauth-callback/imgur")!,
            scope: "",
            state: state) { result in
                switch result {
                case .success(let (credential, _, _)):
                    self.didSignIn(name: serviceParameters["name"], credential: credential)
                case .failure(let error):
                    self.showErrorAlert(name: serviceParameters["name"], error: error)
                }
        }
    }
    
    // MARK: Twitter
    func doOAuthTwitter(_ serviceParameters: [String:String]){
        let oauthswift = OAuth1Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            requestTokenUrl: "https://api.twitter.com/oauth/request_token",
            authorizeUrl:    "https://api.twitter.com/oauth/authorize",
            accessTokenUrl:  "https://api.twitter.com/oauth/access_token"
        )
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "https://oauthswift.huatuo.xyz/callback/twitter")!) { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    func testTwitter(_ oauthswift: OAuth1Swift) {
        // The authenticated user: one of the few endpoints which do not need a paid access level
        let _ = oauthswift.client.get("https://api.twitter.com/2/users/me", parameters: [:]) { result in
            switch result {
            case .success(let response):
                let jsonDict = try? response.jsonObject()
                self.showTestResult(jsonDict)
            case .failure(let error):
                self.showTestError(error)
            }
        }
    }
    
    // MARK: Flickr
    func doOAuthFlickr(_ serviceParameters: [String:String]){
        let oauthswift = OAuth1Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            requestTokenUrl: "https://www.flickr.com/services/oauth/request_token",
            authorizeUrl:    "https://www.flickr.com/services/oauth/authorize",
            accessTokenUrl:  "https://www.flickr.com/services/oauth/access_token"
        )
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "oauth-swift://oauth-callback/flickr")!) { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    
    func testFlickr (_ oauthswift: OAuth1Swift, consumerKey: String) {
        let url :String = "https://api.flickr.com/services/rest/"
        let parameters :Dictionary = [
            "method"         : "flickr.photos.search",
            "api_key"        : consumerKey,
            "user_id"        : "128483205@N08",
            "format"         : "json",
            "nojsoncallback" : "1",
            "extras"         : "url_q,url_z"
        ]
        let _ = oauthswift.client.get(url, parameters: parameters) { result in
            switch result {
            case .success(let response):
                let jsonDict = try? response.jsonObject()
                self.showTestResult(jsonDict)
            case .failure(let error):
                self.showTestError(error)
            }
        }
    }
    
    // MARK: Github
    func doOAuthGithub(_ serviceParameters: [String:String]){
        let oauthswift = OAuth2Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            authorizeUrl:   "https://github.com/login/oauth/authorize",
            accessTokenUrl: "https://github.com/login/oauth/access_token",
            responseType:   "code"
        )
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let state = generateState(withLength: 20)
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "oauth-swift://oauth-callback/github")!, scope: "user", state: state) { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    
    /// The user who signed in: login, name, avatar...
    func testGithub(_ oauthswift: OAuth2Swift) {
        let _ = oauthswift.client.get(
            "https://api.github.com/user", parameters: [:],
            headers: ["Accept": "application/vnd.github+json"]) { result in
            switch result {
            case .success(let response):
                let jsonDict = try? response.jsonObject()
                self.showTestResult(jsonDict)
            case .failure(let error):
                self.showTestError(error)
            }
        }
    }
    
    //MARK: Salesforce
    func doOAuthSalesforce(_ serviceParameters: [String:String]){
        let oauthswift = OAuth2Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            authorizeUrl:   "https://login.salesforce.com/services/oauth2/authorize",
            accessTokenUrl: "https://login.salesforce.com/services/oauth2/token",
            responseType:   "code"
        )
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let state = generateState(withLength: 20)
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "oauth-swift://oauth-callback/salesforce")!, scope: "full", state: state) { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    
    // MARK: Instagram
    func doOAuthInstagram(_ serviceParameters: [String:String]){
        let oauthswift = OAuth2Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            authorizeUrl:   "https://api.instagram.com/oauth/authorize",
            responseType:   "token"
            // or
            // accessTokenUrl: "https://api.instagram.com/oauth/access_token",
            // responseType:   "code"
        )
        
        let state = generateState(withLength: 20)
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "oauth-swift://oauth-callback/instagram")!, scope: "likes+comments", state:state) { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    
    func testInstagram(_ oauthswift: OAuth2Swift) {
        let url :String = "https://api.instagram.com/v1/users/1574083/?access_token=\(oauthswift.client.credential.oauthToken)"
        let parameters :Dictionary = Dictionary<String, AnyObject>()
        let _ = oauthswift.client.get(url, parameters: parameters) { result in
            switch result {
            case .success(let response):
                let jsonDict = try? response.jsonObject()
                self.showTestResult(jsonDict)
            case .failure(let error):
                self.showTestError(error)
            }
        }
    }
    
    // MARK: Foursquare
    func doOAuthFoursquare(_ serviceParameters: [String:String]){
        let oauthswift = OAuth2Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            authorizeUrl:   "https://foursquare.com/oauth2/authorize",
            responseType:   "token"
        )
        
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "oauth-swift://oauth-callback/foursquare")!, scope: "", state: "") { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    
    // MARK: Fitbit
    func doOAuthFitbit(_ serviceParameters: [String:String]){
        let oauthswift = OAuth1Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            requestTokenUrl: "https://api.fitbit.com/oauth/request_token",
            authorizeUrl:    "https://www.fitbit.com/oauth/authorize?display=touch",
            accessTokenUrl:  "https://api.fitbit.com/oauth/access_token"
        )
        
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "oauth-swift://oauth-callback/fitbit")!) { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    
    func doOAuthFitbit2(_ serviceParameters: [String:String]) {
        let oauthswift = OAuth2Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            authorizeUrl:   "https://www.fitbit.com/oauth2/authorize",
            accessTokenUrl: "https://api.fitbit.com/oauth2/token",
            responseType:   "code"
        )
        oauthswift.accessTokenBasicAuthentification = true
        
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let state = generateState(withLength: 20)
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "oauth-swift://oauth-callback/fitbit2")!, scope: "profile weight", state: state) { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    func testFitbit2(_ oauthswift: OAuth2Swift) {
        let _ = oauthswift.client.get(
            "https://api.fitbit.com/1/user/-/profile.json",
            parameters: [:]) { result in
                switch result {
                case .success(let response):
                    let jsonDict = try? response.jsonObject()
                    self.showTestResult(jsonDict)
                case .failure(let error):
                    self.showTestError(error)
                }
        }
    }
    
    // MARK: Withings
    func doOAuthWithings(_ serviceParameters: [String:String]){
        let oauthswift = OAuth1Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            requestTokenUrl: "https://oauth.withings.com/account/request_token",
            authorizeUrl:    "https://oauth.withings.com/account/authorize",
            accessTokenUrl:  "https://oauth.withings.com/account/access_token"
        )
        
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "oauth-swift://oauth-callback/withings")!) { result in
            switch result {
            case .success(let (credential, _, parameters)):
                self.didSignIn(name: serviceParameters["name"], credential: credential, extras: ["userid": parameters["userid"] as? String ?? ""])
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    func testWithings(_ oauthswift: OAuth1Swift, userId : String) {
        oauthswift.client.paramsLocation = .requestURIQuery
        let _ = oauthswift.client.get(
            "https://wbsapi.withings.net/v2/measure",
            parameters: ["action": "getactivity", "userid": userId, "date":"2016-02-15"]) { result in
                switch result {
                case .success(let response):
                    let jsonDict = try? response.jsonObject()
                    self.showTestResult(jsonDict)
                case .failure(let error):
                    self.showTestError(error)
                }
        }
    }
    func doOAuthWithings2(_ serviceParameters: [String:String]){
        let oauthswift = OAuth2Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            authorizeUrl:   "https://account.withings.com/oauth2_user/authorize2",
            accessTokenUrl: "https://wbsapi.withings.net/v2/oauth2",
            responseType:   "code",
            customKeypath: "body",
            customAccessTokenParams: ["action":"requesttoken"]
        )
        
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "oauth-swift://oauth-callback/withings")!,
        scope: "user.metrics,user.activity,user.sleepevents",
        state: "TEST") { result in
            switch result {
            case .success(let (credential, _, parameters)):
                self.didSignIn(name: serviceParameters["name"], credential: credential, extras: ["userid": parameters["userid"] as? String ?? ""])
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    func testWithings2(_ oauthswift: OAuth2Swift, userId : String) {
        oauthswift.client.paramsLocation = .requestURIQuery
        let _ = oauthswift.client.get(
            "https://wbsapi.withings.net/v2/measure",
            parameters: ["action": "getactivity", "userid": userId, "date":"2022-01-01"]) { result in
                switch result {
                case .success(let response):
                    let jsonDict = try? response.jsonObject()
                    self.showTestResult(jsonDict)
                case .failure(let error):
                    self.showTestError(error)
                }
        }
    }

    
    // MARK: Linkedin
    func doOAuthLinkedin(_ serviceParameters: [String:String]){
        let oauthswift = OAuth1Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            requestTokenUrl: "https://api.linkedin.com/uas/oauth/requestToken",
            authorizeUrl:    "https://api.linkedin.com/uas/oauth/authenticate",
            accessTokenUrl:  "https://api.linkedin.com/uas/oauth/accessToken"
        )
        
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "oauth-swift://oauth-callback/linkedin")!) { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    func testLinkedin(_ oauthswift: OAuth1Swift) {
        let _ = oauthswift.client.get(
        "https://api.linkedin.com/v1/people/~", parameters: [:]) { result in
            switch result {
            case .success(let response):
                let dataString = response.string!
                self.showTestResult(dataString)
            case .failure(let error):
                self.showTestError(error)
            }
        }
    }
    
    func doOAuthLinkedin2(_ serviceParameters: [String:String]){
        let oauthswift = OAuth2Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            authorizeUrl:   "https://www.linkedin.com/uas/oauth2/authorization",
            accessTokenUrl: "https://www.linkedin.com/uas/oauth2/accessToken",
            responseType:   "code"
        )
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let state = generateState(withLength: 20)
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "https://oauthswift.huatuo.xyz/callback/linkedin2")!, scope: "r_fullprofile", state: state) { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    func testLinkedin2(_ oauthswift: OAuth2Swift) {
        let _ = oauthswift.client.get(
        "https://api.linkedin.com/v1/people/~?format=json", parameters: [:]) { result in
            switch result {
            case .success(let response):
                let dataString = response.string!
                self.showTestResult(dataString)
            case .failure(let error):
                self.showTestError(error)
            }
        }
    }
    
    // MARK: Smugmug
    func doOAuthSmugmug(_ serviceParameters: [String:String]){
        let oauthswift = OAuth1Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            requestTokenUrl: "https://api.smugmug.com/services/oauth/getRequestToken.mg",
            authorizeUrl:    "https://api.smugmug.com/services/oauth/authorize.mg",
            accessTokenUrl:  "https://api.smugmug.com/services/oauth/getAccessToken.mg"
        )
        oauthswift.allowMissingOAuthVerifier = true
        
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        // NOTE: Smugmug's callback URL is configured on their site and the one passed in is ignored.
        let _ = oauthswift.authorize(
        withCallbackURL: "oauth-swift://oauth-callback/smugmug") { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    
    // MARK: Dropbox
    func doOAuthDropbox(_ serviceParameters: [String:String]){
        let oauthswift = OAuth2Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            authorizeUrl:   "https://www.dropbox.com/oauth2/authorize",
            accessTokenUrl: "https://api.dropbox.com/oauth2/token",
            responseType:   "token"
        )
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "oauth-swift://oauth-callback/dropbox")!, scope: "", state: "") { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    
    // MARK: Dribbble
    func doOAuthDribbble(_ serviceParameters: [String:String]){
        let oauthswift = OAuth2Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            authorizeUrl:   "https://dribbble.com/oauth/authorize",
            accessTokenUrl: "https://dribbble.com/oauth/token",
            responseType:   "code"
        )
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "oauth-swift://oauth-callback/dribbble")!, scope: "", state: "") { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    
    // MARK: BitBucket
    func doOAuthBitBucket(_ serviceParameters: [String:String]){
        let oauthswift = OAuth1Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            requestTokenUrl: "https://bitbucket.org/api/1.0/oauth/request_token",
            authorizeUrl:    "https://bitbucket.org/api/1.0/oauth/authenticate",
            accessTokenUrl:  "https://bitbucket.org/api/1.0/oauth/access_token"
        )
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "oauth-swift://oauth-callback/bitbucket")!) { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    func testBitBucket(_ oauthswift: OAuth1Swift) {
        let _ = oauthswift.client.get(
        "https://bitbucket.org/api/1.0/user", parameters: [:]) { result in
            switch result {
            case .success(let response):
                let dataString = response.string!
                self.showTestResult(dataString)
            case .failure(let error):
                self.showTestError(error)
            }
        }
    }
    
    // MARK: Google
    func doOAuthGoogle(_ serviceParameters: [String:String]){
        let oauthswift = OAuth2Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            authorizeUrl:   "https://accounts.google.com/o/oauth2/auth",
            accessTokenUrl: "https://accounts.google.com/o/oauth2/token",
            responseType:   "code"
        )
        // For googgle the redirect_uri should match your this syntax: your.bundle.id:/oauth2Callback
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        oauthswift.allowMissingStateCheck = true
        // in plist define a url schem with: your.bundle.id:
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "https://oauthswift.huatuo.xyz/callback/google")!, scope: "https://www.googleapis.com/auth/drive", state: "") { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    
    // MARK/ Intuit
    func doOAuthIntuit(_ serviceParameters: [String:String]){
        let oauthswift = OAuth1Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            requestTokenUrl: "https://oauth.intuit.com/oauth/v1/get_request_token",
            authorizeUrl:    "https://appcenter.intuit.com/Connect/Begin",
            accessTokenUrl:  "https://oauth.intuit.com/oauth/v1/get_access_token"
        )
        
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "oauth-swift://oauth-callback/intuit")!) { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    func testIntuit(_ oauthswift: OAuth1Swift, serviceParameters: [String:String]){
        guard let companyId = serviceParameters["companyId"] else { return }
        
        let _ = oauthswift.client.get("https://sandbox-quickbooks.api.intuit.com/v3/company/\(companyId)/account/1", headers: ["Accept":"application/json"]) { result in
            switch result {
            case .success(let response):
                if let jsonDict = try? response.jsonObject(options: .allowFragments) , let dico = jsonDict as? [String: AnyObject] {
                    self.showTestResult(dico)
                    
                    // XXX to generate with good date etc...
                    let jsonUpdate: [String : Any] = [
                        "Name": "Accounts Payable (A/P)",
                        "SubAccount": false,
                        "FullyQualifiedName": "Accounts Payable (A/P)",
                        "Active": true,
                        "Classification": "Liability",
                        "Description": "Description added during update.",
                        "AccountType": "Accounts Payable",
                        "AccountSubType": "AccountsPayable",
                        "CurrentBalance": -1091.23,
                        "CurrentBalanceWithSubAccounts": -1091.23,
                        "domain": "QBO",
                        "sparse": false,
                        "Id": "33",
                        "SyncToken": "0",
                        "MetaData": [
                            "CreateTime": "2014-09-12T10:12:02-07:00",
                            "LastUpdatedTime": "2015-06-30T15:09:07-07:00"
                        ]
                    ]
                    
                    // FIXME #80
                    let _ = oauthswift.client.post(
                        "https://sandbox-quickbooks.api.intuit.com/v3/company/\(companyId)/account?operation=update", parameters: jsonUpdate,
                        headers: ["Accept": "application/json", "Content-Type":"application/json"]) { result in
                            switch result {
                            case .success(let response):
                                self.showTestResult(response.data)
                            case .failure(let error):
                                self.showTestError(error)
                            }
                    }
                }
                else {
                    self.showTestResult(nil)
                }
            case .failure(let error):
                self.showTestError(error)
            }
        }
    }
    
    // MARK: Zaim
    func doOAuthZaim(_ serviceParameters: [String:String]){
        let oauthswift = OAuth1Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            requestTokenUrl: "https://api.zaim.net/v2/auth/request",
            authorizeUrl:    "https://auth.zaim.net/users/auth",
            accessTokenUrl:  "https://api.zaim.net/v2/auth/access"
        )
        
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "oauth-swift://oauth-callback/zaim")!) { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    
    // MARK: Tumblr
    func doOAuthTumblr(_ serviceParameters: [String:String]){
        let oauthswift = OAuth1Swift(
            consumerKey:     serviceParameters["consumerKey"]!,
            consumerSecret:  serviceParameters["consumerSecret"]!,
            requestTokenUrl: "https://www.tumblr.com/oauth/request_token",
            authorizeUrl:    "https://www.tumblr.com/oauth/authorize",
            accessTokenUrl:  "https://www.tumblr.com/oauth/access_token"
        )
        
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "oauth-swift://oauth-callback/tumblr")!) { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    func testTumblr(_ oauthswift: OAuth1Swift, serviceParameters: [String:String]){
        let _ = oauthswift.client.get(
        "https://api.tumblr.com/v2/user/info", headers: ["Accept":"application/json"]) { result in
            switch result {
            case .success(let response):
                if let jsonDict = try? response.jsonObject(options: .allowFragments) , let dico = jsonDict as? [String: Any] {
                    self.showTestResult(dico)
                }
                else {
                    self.showTestResult(nil)
                }
            case .failure(let error):
                self.showTestError(error)
            }
        }
        
        let url = serviceParameters["blogURL"] ?? "good.tumblr.com"
        let _ = oauthswift.client.post(
        "https://api.tumblr.com/v2/user/follow", parameters: ["url": url]) { result in
            switch result {
            case .success(let response):
                let dataString = response.string!
                self.showTestResult(dataString)
            case .failure(let error):
                self.showTestError(error)
            }
        }
    }
    
    
    // MARK: Slack
    func doOAuthSlack(_ serviceParameters: [String:String]){
        let oauthswift = OAuth2Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            authorizeUrl:   "https://slack.com/oauth/authorize",
            accessTokenUrl: "https://slack.com/api/oauth.access",
            responseType:   "code"
        )
        
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let state = generateState(withLength: 20)
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "oauth-swift://oauth-callback/slack")!, scope: "", state: state) { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    
    // MARK: Uber
    func doOAuthUber(_ serviceParameters: [String:String]){
        let oauthswift = OAuth2Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            authorizeUrl:   "https://login.uber.com/oauth/authorize",
            accessTokenUrl: "https://login.uber.com/oauth/token",
            responseType:   "code",
            contentType:    "multipart/form-data"
        )
        
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let state = generateState(withLength: 20)
        let redirectURL = "https://oauthswift.huatuo.xyz/callback/uber".addingPercentEncoding(withAllowedCharacters: CharacterSet.urlHostAllowed)
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: redirectURL!)!, scope: "profile", state: state) { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    
    // MARK Gitter
    func doOAuthGitter(_ serviceParameters: [String:String]){
        let oauthswift = OAuth2Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            authorizeUrl:   "https://gitter.im/login/oauth/authorize",
            accessTokenUrl: "https://gitter.im/login/oauth/token",
            responseType:   "code"
        )
        
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let state = generateState(withLength: 20)
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "oauth-swift://oauth-callback/gitter")!, scope: "flow", state: state) { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    
    // MAK : Facebook
    func doOAuthFacebook(_ serviceParameters: [String:String]) {
        let oauthswift = OAuth2Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            authorizeUrl:   "https://www.facebook.com/dialog/oauth",
            accessTokenUrl: "https://graph.facebook.com/oauth/access_token",
            responseType:   "code"
        )
        
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let state = generateState(withLength: 20)
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "https://oauthswift.huatuo.xyz/callback/facebook")!, scope: "public_profile", state: state) { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    func testFacebook(_ oauthswift: OAuth2Swift) {
        let _ = oauthswift.client.get(
        "https://graph.facebook.com/me?") { result in
            switch result {
            case .success(let response):
                let dataString = response.string!
                self.showTestResult(dataString)
            case .failure(let error):
                self.showTestError(error)
            }
        }
    }
    
    // MARK: Hatena
    func doOAuthHatena(_ serviceParameters: [String:String]){
        let oauthswift = OAuth1Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            requestTokenUrl: "https://www.hatena.com/oauth/initiate",
            authorizeUrl:    "https://www.hatena.ne.jp/oauth/authorize",
            accessTokenUrl:  "https://www.hatena.com/oauth/token"
        )
        
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "https://oauthswift.huatuo.xyz/callback/hatena")!) { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    
    // MARK: Trello
    func doOAuthTrello(_ serviceParameters: [String:String]) {
        let oauthswift = OAuth1Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            requestTokenUrl:    "https://trello.com/1/OAuthGetRequestToken",
            authorizeUrl:       "https://trello.com/1/OAuthAuthorizeToken",
            accessTokenUrl:     "https://trello.com/1/OAuthGetAccessToken"
        )
        
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "https://oauthswift.huatuo.xyz/callback/trello")!) { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    
    func testTrello(_ oauthswift: OAuth1Swift) {
        let _ = oauthswift.client.get(
        "https://trello.com/1/members/me/boards") { result in
            switch result {
            case .success(let response):
                let dataString = response.string!
                self.showTestResult(dataString)
            case .failure(let error):
                self.showTestError(error)
            }
        }
    }
    
    // MARK: Buffer
    func doOAuthBuffer(_ serviceParameters: [String:String]) {
        let oauthswift = OAuth2Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            authorizeUrl:   "https://bufferapp.com/oauth2/authorize",
            accessTokenUrl: "https://api.bufferapp.com/1/oauth2/token.json",
            responseType:   "code"
        )
        let state = generateState(withLength: 20)
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "https://oauthswift.huatuo.xyz/callback/buffer")!, scope: "", state: state) { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    
    func testBuffer(_ oauthswift: OAuth2Swift) {
        let _ = oauthswift.client.get(
        "https://api.bufferapp.com/1/user.json") { result in
            switch result {
            case .success(let response):
                let dataString = response.string!
                self.showTestResult(dataString)
            case .failure(let error):
                self.showTestError(error)
            }
        }
    }
    
    // MARK: Goodreads
    func doOAuthGoodreads(_ serviceParameters: [String:String]) {
        let oauthswift = OAuth1Swift(
            consumerKey:        serviceParameters["consumerKey"]!,
            consumerSecret:     serviceParameters["consumerSecret"]!,
            requestTokenUrl:    "https://www.goodreads.com/oauth/request_token",
            authorizeUrl:       "https://www.goodreads.com/oauth/authorize?mobile=1",
            accessTokenUrl:     "https://www.goodreads.com/oauth/access_token"
        )
        oauthswift.allowMissingOAuthVerifier = true
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        // The callback url you set here doesn't seem to make a differnce,
        // you have to set it up at the site when you get your developer key.
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "oauth-swift://oauth-callback/goodreads")!) { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    
    func testGoodreads(_ oauthswift: OAuth1Swift) {
        let _ = oauthswift.client.get(
        "https://www.goodreads.com/api/auth_user") { result in
            switch result {
            case .success(let response):
                // Most Goodreads methods return XML, you'll need a way to parse it.
                let dataString = response.string!
                self.showTestResult(dataString)
            case .failure(let error):
                self.showTestError(error)
            }
        }
    }
    
    // MARK: Typetalk
    func doOAuthTypetalk(_ serviceParameters: [String:String]) {
        let oauthswift = OAuth2Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            authorizeUrl:   "https://typetalk.in/oauth2/authorize",
            accessTokenUrl: "https://typetalk.in/oauth2/access_token",
            responseType:   "code"
        )
        let state = generateState(withLength: 20)
        
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "https://oauthswift.huatuo.xyz/callback/typetalk")!, scope: "", state: state) { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    
    func testTypetalk(_ oauthswift: OAuth2Swift) {
        let _ = oauthswift.client.get(
        "https://typetalk.in/api/v1/profile") { result in
            switch result {
            case .success(let response):
                let dataString = response.string!
                self.showTestResult(dataString)
            case .failure(let error):
                self.showTestError(error)
            }
        }
    }
    
    // MARK: SoundCloud
    func doOAuthSoundCloud(_ serviceParameters: [String:String]) {
        let oauthswift = OAuth2Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            authorizeUrl:   "https://soundcloud.com/connect",
            accessTokenUrl: "https://api.soundcloud.com/oauth2/token",
            responseType:   "code"
        )
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let state = generateState(withLength: 20)
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "https://oauthswift.huatuo.xyz/callback/soundcloud")!, scope: "", state: state) { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    
    func testSoundCloud(_ oauthswift: OAuth2Swift, _ oauthToken: String) {
        let _ = oauthswift.client.get(
        "https://api.soundcloud.com/me?oauth_token=\(oauthToken)") { result in
            switch result {
            case .success(let response):
                let dataString = response.string!
                self.showTestResult(dataString)
            case .failure(let error):
                self.showTestError(error)
            }
        }
    }
    
    // MARK: Wordpress
    func doOAuthWordpress(_ serviceParameters: [String:String]) {
        let wordpressURL = serviceParameters["url"] ?? "https://localhost/wordpress"
        let oauthswift = OAuth1Swift(
            consumerKey:        serviceParameters["consumerKey"]!,
            consumerSecret:     serviceParameters["consumerSecret"]!,
            requestTokenUrl:    "\(wordpressURL)/oauth1/request",
            authorizeUrl:       "\(wordpressURL)/oauth1/authorize",
            accessTokenUrl:     "\(wordpressURL)/oauth1/access"
            
        )
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        // The callback url you set here doesn't seem to make a differnce,
        // you have to set it up at the site when you get your developer key.
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "oauth-swift://oauth-callback/wordpress")!) { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
                
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
        
    }
    
    // MARK: Digu
    func doOAuthDigu(_ serviceParameters: [String:String]){
        let oauthswift = OAuth2Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            authorizeUrl:   "https://digu.io/login/oauth/authorize",
            accessTokenUrl: "https://digu.io/login/oauth/access_token",
            responseType:   "code"
        )
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let state = generateState(withLength: 20)
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "oauth-swift://oauth-callback/digu")!, scope: "user,news,statuses", state: state) { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    
    // MARK: Noun
    func doOAuthNoun(_ serviceParameters: [String:String]) {
        let oauthswift = OAuth1Swift(
            consumerKey:        serviceParameters["consumerKey"]!,
            consumerSecret:     serviceParameters["consumerSecret"]!,
            requestTokenUrl:    "",
            authorizeUrl:       "",
            accessTokenUrl: ""
        )
        self.oauthswift = oauthswift
        
        self.testNoun(oauthswift)
    }
    func testNoun(_ oauthswift: OAuth1Swift) {
        let _ = oauthswift.client.get("https://api.thenounproject.com/icon/apple") { result in
            switch result {
            case .success(let response):
                let dataJSON = try? response.jsonObject()
                self.showTestResult(dataJSON)
            case .failure(let error):
                self.showTestError(error)
            }
        }
    }
    
    // MARK: Lyft
    func doOAuthLyft(_ serviceParameters: [String:String]){
        let oauthswift = OAuth2Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            authorizeUrl:   "https://api.lyft.com/oauth/authorize",
            accessTokenUrl: "https://api.lyft.com/oauth/token",
            responseType:   "code",
            contentType:    "application/json"
        )
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let state = generateState(withLength: 20)
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "oauth-swift://oauth-callback/lift")!, scope: "rides.read", state: state) { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
  
    // MARK: Twitch
    func doOAuthTwitch(_ serviceParameters: [String:String]){
        let oauthswift = OAuth2Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            authorizeUrl:   "https://id.twitch.tv/oauth2/authorize",
            accessTokenUrl: "https://id.twitch.tv/oauth2/token",
            responseType:   "code",
            contentType:    "application/json"
        )
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()
        let state = generateState(withLength: 20)
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "oauth-swift://oauth-callback/twitch")!, scope: "user_read", state: state) { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    
    func testTwitch(_ oauthswift: OAuth2Swift, _ oauthToken: String) {
        let _ = oauthswift.client.get(
        "https://api.twitch.tv/kraken/user?oauth_token=\(oauthToken)", headers: ["Accept":"application/vnd.twitchtv.v5+json"]) { result in
            switch result {
            case .success(let response):
                let dataString = response.string!
                self.showTestResult(dataString)
            case .failure(let error):
                self.showTestError(error)
            }
        }
    }
    
    // MARK: DPoP
    /// Any OAuth2 server which supports DPoP (RFC 9449), with authorization code and PKCE.
    ///
    /// Fill the "DPoP" service into the configuration file: your client id as `consumerKey`,
    /// `authorizeUrl`, `accessTokenUrl`, `scope` and optionally `resourceUrl`, a protected resource to request.
    /// To configure many servers, add other services with a name which ends with "DPoP", for instance "Okta DPoP".
    /// For instance
    /// - Okta: https://{domain}/oauth2/default/v1/authorize, .../v1/token and .../v1/userinfo
    /// - Keycloak: https://{host}/realms/{realm}/protocol/openid-connect/auth, .../token and .../userinfo
    ///
    /// The redirect URI to register on the server is oauth-swift://oauth-callback/dpop
    func doOAuthDPoP(_ serviceParameters: [String:String]) {
        guard let authorizeUrl = serviceParameters["authorizeUrl"], !authorizeUrl.isEmpty,
            let accessTokenUrl = serviceParameters["accessTokenUrl"], !accessTokenUrl.isEmpty else {
                let message = "Please fill authorizeUrl and accessTokenUrl of \(serviceParameters["name"] ?? "DPoP") service into configuration file \(self.confPath)"
                print(message)
                Queue.main.async { [unowned self] in
                    self.showAlertView(title: "DPoP server not configured", message: message)
                }
                return
        }
        guard #available(iOS 13.0, macOS 10.15, *) else {
            // On older versions implement OAuthSwiftDPoPSigner with your own key
            print("OAuthSwiftDPoPP256Signer is not available")
            self.showAlertView(title: "DPoP not available", message: "OAuthSwiftDPoPP256Signer is not available on this version of the system")
            return
        }
        let oauthswift = OAuth2Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            authorizeUrl:   authorizeUrl,
            accessTokenUrl: accessTokenUrl,
            responseType:   "code"
        )
        self.oauthswift = oauthswift
        oauthswift.authorizeURLHandler = getURLHandler()

        // Enable DPoP: the tokens will be bound to the private key of this signer.
        // An application which keeps the tokens must also keep the key: the demo saves `signer.rawRepresentation`
        // with the tokens and restores it with `OAuthSwiftDPoPP256Signer(rawRepresentation:)`,
        // see saveSession(_:), restoreSessions() and SessionStore.
        let signer = OAuthSwiftDPoPP256Signer()
        oauthswift.client.credential.dpopSigner = signer

        guard let codeVerifier = generateCodeVerifier(), let codeChallenge = generateCodeChallenge(codeVerifier: codeVerifier) else {
            return
        }
        let state = generateState(withLength: 20)
        let _ = oauthswift.authorize(
            withCallbackURL: URL(string: "oauth-swift://oauth-callback/dpop")!, scope: serviceParameters["scope"] ?? "", state: state,
            codeChallenge: codeChallenge, codeChallengeMethod: "S256", codeVerifier: codeVerifier) { result in
            switch result {
            case .success(let (credential, _, _)):
                // "DPoP" if the server bound the token to the key, "Bearer" if it does not support DPoP
                print("token_type: \(credential.oauthTokenType ?? "unknown")")
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }

    func testDPoP(_ oauthswift: OAuth2Swift, _ resourceUrl: String?) {
        guard let resourceUrl = resourceUrl, !resourceUrl.isEmpty else {
            return
        }
        // Nothing specific to do: the request is sent with the access token and a DPoP proof,
        // and it is sent again with a nonce if the server asks for one.
        let _ = oauthswift.startAuthorizedRequest(resourceUrl, method: .GET, parameters: [:]) { result in
            switch result {
            case .success(let response):
                self.showTestResult(response.string)
            case .failure(let error):
                self.showTestError(error)
            }
        }
    }

    func doOauthReddit(_ serviceParameters: [String:String]) {
        let oauthswift = OAuth2Swift(
            consumerKey:    serviceParameters["consumerKey"]!,
            consumerSecret: serviceParameters["consumerSecret"]!,
            authorizeUrl:   "https://www.reddit.com/api/v1/authorize.compact",
            accessTokenUrl: "https://www.reddit.com/api/v1/access_token",
            responseType:   "code",
            contentType:    "application/json"
        )
        self.oauthswift = oauthswift
        oauthswift.accessTokenBasicAuthentification = true
        oauthswift.authorizeURLHandler = getURLHandler()
        let state = generateState(withLength: 20)
        let _ = oauthswift.authorize(
        withCallbackURL: URL(string: "oauth-swift://oauth-callback/reddit")!, scope: "read", state: state) { result in
            switch result {
            case .success(let (credential, _, _)):
                self.didSignIn(name: serviceParameters["name"], credential: credential)
            case .failure(let error):
                self.showErrorAlert(name: serviceParameters["name"], error: error)
            }
        }
    }
    
    func testReddit(_ oauthswift: OAuth2Swift, _ oauthToken: String) {
        let applicationName = ""    // Provided by developer
        let username = ""           // Provided by developer
        let userAgent = "ios:\(applicationName):1.0 (by /u/\(username)"
        let headers = ["Authorization": "Bearer \(oauthToken)", "User-Agent": userAgent]
        let _ = oauthswift.client.get(
        "https://oauth.reddit.com/r/all", headers: headers) { result in
            switch result {
            case .success(let response):
                let dataString = response.string!
                self.showTestResult(dataString)
            case .failure(let error):
                self.showTestError(error)
            }
        }
    }
    // MARK: test requests which were part of the sign-in
    func testDropbox(_ oauthswift: OAuth2Swift) {
        // Get Dropbox Account Info
        let parameters =  Dictionary<String, AnyObject>()
        let _ = oauthswift.client.get(
        "https://api.dropbox.com/2/users/get_account", parameters: parameters) { result in
            switch result {
            case .success(let response):
                let jsonDict = try? response.jsonObject()
                self.showTestResult(jsonDict)
            case .failure(let error):
                self.showTestError(error)
            }
        }
    }
    
    func testDribbble(_ oauthswift: OAuth2Swift) {
        // Get User
        let parameters =  [String: Any]()
        let _ = oauthswift.client.get("https://api.dribbble.com/v1/user?access_token=\(oauthswift.client.credential.oauthToken)", parameters: parameters) { result in
            switch result {
            case .success(let response):
                let jsonDict = try? response.jsonObject()
                self.showTestResult(jsonDict)
            case .failure(let error):
                self.showTestError(error)
            }
        }
    }
    
    func testGoogle(_ oauthswift: OAuth2Swift) {
        let parameters =  Dictionary<String, AnyObject>()
        // Multi-part upload
        let _ = oauthswift.client.postImage(
        "https://www.googleapis.com/upload/drive/v2/files", parameters: parameters, image: self.snapshot()) { result in
            switch result {
            case .success(let response):
                let jsonDict = try? response.jsonObject()
                self.showTestResult(jsonDict)
            case .failure(let error):
                self.showTestError(error)
            }
        }
    }
}

let services = Services()

// MARK: - Design

/// A message for the user: a token, the response of a request, an error...
struct Alert {
    enum Style {
        case info, success, failure
    }
    /// A text with a caption, displayed with a fixed width font: a token, a response
    struct Block {
        let title: String
        let text: String
    }
    var style: Style = .info
    var title: String
    var message: String? = nil
    var blocks: [Block] = []
    var button: String = "Close"
    /// Something to do next. If there is one, the alert can also be closed without doing it.
    var action: (() -> Void)? = nil
    /// Another thing which can be done instead
    var secondaryButton: String? = nil
    var secondaryAction: (() -> Void)? = nil
    
    /// How an alert was closed
    enum Choice {
        case action, secondaryAction, close
    }
}

/// A service which is signed in.
final class Session {
    let credential: OAuthSwiftCredential
    /// To do requests: the object of the sign-in, or one made from the saved tokens
    let oauthswift: OAuthSwift
    /// Values of the token response which are needed by the test request of some services
    let extras: [String: String]
    /// true if the tokens were read from the Keychain, false if they were received since the application was launched
    let isRestored: Bool
    /// false if the tokens could not be written into the Keychain
    var isSaved = true
    
    init(credential: OAuthSwiftCredential, oauthswift: OAuthSwift, extras: [String: String], isRestored: Bool) {
        self.credential = credential
        self.oauthswift = oauthswift
        self.extras = extras
        self.isRestored = isRestored
    }
}

enum ServiceState {
    /// no consumer key
    case notConfigured
    /// ready to sign in
    case configured
    /// a token was received, or was read from the Keychain when the application was launched
    case signedIn
    
    init(_ service: String) {
        guard let parameters = services[service], Services.isConfigured(parameters) else {
            self = .notConfigured
            return
        }
        self = parameters["authentified"] == "1" ? .signedIn : .configured
    }
    
    /// A few words for the state, nothing for the usual one.
    var text: String? {
        switch self {
        case .notConfigured: return "Not configured"
        case .configured: return nil
        case .signedIn: return "Signed in"
        }
    }
}

/// The colors of the application. They follow the light or dark appearance.
enum Theme {
    #if os(iOS)
    /// The buttons: the orange of the icon, darker on a light background to stay readable.
    static let accent = UIColor { traits in
        return traits.userInterfaceStyle == .dark
            ? UIColor(red: 1.00, green: 0.45, blue: 0.27, alpha: 1)
            : UIColor(red: 0.83, green: 0.25, blue: 0.07, alpha: 1)
    }
    static let signedIn = UIColor { traits in
        return traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.19, green: 0.82, blue: 0.35, alpha: 1)
            : UIColor(red: 0.10, green: 0.50, blue: 0.22, alpha: 1)
    }
    static let notConfigured = UIColor.secondaryLabel
    #elseif os(OSX)
    static var accent: NSColor {
        if #available(macOS 10.14, *) {
            return NSColor.controlAccentColor
        }
        return NSColor.linkColor
    }
    static let signedIn = NSColor.systemGreen
    static let notConfigured = NSColor.secondaryLabelColor
    #endif
}

extension ServiceState {
    #if os(iOS)
    var color: UIColor {
        switch self {
        case .notConfigured: return Theme.notConfigured
        case .configured: return UIColor.label
        case .signedIn: return Theme.signedIn
        }
    }
    #elseif os(OSX)
    var color: NSColor {
        switch self {
        case .notConfigured: return Theme.notConfigured
        case .configured: return NSColor.labelColor
        case .signedIn: return Theme.signedIn
        }
    }
    #endif
}
let DocumentDirectory = NSSearchPathForDirectoriesInDomains(.documentDirectory, .userDomainMask, true)[0]
let FileManager: FileManager = Foundation.FileManager.default

extension ViewController {
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        // Load config from files
        initConf()
        
        // Sign in again the services whose tokens were saved
        restoreSessions()
        
        // The library posts this notification for the callback URL given to OAuthSwift.handle(url:)
        self.callbackObserver = OAuthSwift.notificationCenter.addObserver(forName: OAuthSwift.didHandleCallbackURL, object: nil, queue: nil) { [weak self] _ in
            self?.didReceiveCallback = true
        }
        
        // init now web view handler
        let _ = internalWebViewController.webView
        
        #if os(iOS)
        self.navigationItem.title = "OAuthSwift Demo"
        self.navigationItem.backButtonDisplayMode = .minimal
        self.view.backgroundColor = .systemGroupedBackground
        let tableView: UITableView = UITableView(frame: self.view.bounds, style: .insetGrouped)
        tableView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        tableView.delegate = self
        tableView.dataSource = self
        self.view.addSubview(tableView)
        self.servicesTableView = tableView
        
        // At the end of the list: what the launch screen displayed
        let copyright = UILabel(frame: CGRect(x: 0, y: 0, width: tableView.bounds.width, height: 64))
        copyright.text = "Copyright © 2016 Dongri Jin. All rights reserved."
        copyright.font = UIFont.preferredFont(forTextStyle: .footnote)
        copyright.adjustsFontForContentSizeCategory = true
        copyright.adjustsFontSizeToFitWidth = true
        copyright.minimumScaleFactor = 0.7
        copyright.textColor = .secondaryLabel
        copyright.textAlignment = .center
        tableView.tableFooterView = copyright
        #endif
    }
    
    // MARK: utility methods
    
    var confPath: String {
        let appPath = "\(DocumentDirectory)/.oauth/"
        if !FileManager.fileExists(atPath: appPath) {
            do {
                try FileManager.createDirectory(atPath: appPath, withIntermediateDirectories: false, attributes: nil)
            }catch {
                print("Failed to create \(appPath)")
            }
        }
        return "\(appPath)Services.plist"
    }
    
    func initConf() {
        initConfOld()
        print("Load configuration from \n\(self.confPath)")
        
        // The configuration is read from two files:
        // - the copy of Services.plist made at the first launch, where keys can be kept out of the project
        // - Services.plist of the project. It is read last: the values filled into it win,
        //   so a change of this file is applied at the next build even if the copy is older
        let path = Bundle.main.path(forResource: "Services", ofType: "plist")
        if let path = path, !FileManager.fileExists(atPath: confPath) {
            do {
                try FileManager.copyItem(atPath: path, toPath: confPath)
            }catch {
                print("Failed to copy empty conf to\(confPath)")
            }
        }
        services.loadFromFile(confPath)
        if let path = path {
            services.loadFromFile(path)
        }
      
        // Configure log level, if desired
        OAuthSwift.setLogLevel(.trace)
    }
    
    func initConfOld() { // TODO Must be removed later
        services["Twitter"] = Twitter
        services["Salesforce"] = Salesforce
        services["Flickr"] = Flickr
        services["Github"] = Github
        services["Instagram"] = Instagram
        services["Foursquare"] = Foursquare
        services["Fitbit"] = Fitbit
        services["Withings"] = Withings
        services["Linkedin"] = Linkedin
        services["Linkedin2"] = Linkedin2
        services["Dropbox"] = Dropbox
        services["Dribbble"] = Dribbble
        services["BitBucket"] = BitBucket
        services["GoogleDrive"] = GoogleDrive
        services["Smugmug "] =  Smugmug
        services["Intuit"] = Intuit
        services["Zaim"] = Zaim
        services["Tumblr"] = Tumblr
        services["Slack"] = Slack
        services["Uber"] = Uber
        services["Digu"] = Digu
    }
    
    func snapshot() -> Data {
        #if os(iOS)
        UIGraphicsBeginImageContext(self.view.frame.size)
        self.view.layer.render(in: UIGraphicsGetCurrentContext()!)
        let fullScreenshot = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        UIImageWriteToSavedPhotosAlbum(fullScreenshot!, nil, nil, nil)
        return fullScreenshot!.jpegData(compressionQuality: 0.5)!
        #elseif os(OSX)
        let rep: NSBitmapImageRep = self.view.bitmapImageRepForCachingDisplay(in: self.view.bounds)!
        self.view.cacheDisplay(in: self.view.bounds, to:rep)
        return rep.tiffRepresentation!
        #endif
    }
    
    // MARK: alerts
    
    /// Show a simple message.
    func showAlertView(title: String, message: String) {
        self.show(Alert(title: title, message: message))
    }
    
    /// Show an alert, or keep it until the displayed one is closed.
    func show(_ alert: Alert) {
        guard Thread.isMainThread else {
            DispatchQueue.main.async { [unowned self] in
                self.show(alert)
            }
            return
        }
        self.pendingAlerts.append(alert)
        self.showNextAlert()
    }
    
    func showNextAlert() {
        guard !self.isShowingAlert, !self.pendingAlerts.isEmpty else {
            return // the next one is shown when the displayed one is closed
        }
        let next = self.pendingAlerts.removeFirst()
        let closed = { [unowned self] (choice: Alert.Choice) in
            self.isShowingAlert = false
            switch choice {
            case .action: next.action?()
            case .secondaryAction: next.secondaryAction?()
            case .close: break
            }
            self.showNextAlert()
        }
        #if os(iOS)
        let controller = AlertViewController(alert: next, onClose: closed)
        self.present(controller, animated: true, completion: nil)
        // false if the alert could not be presented: there is nothing to wait for
        self.isShowingAlert = controller.presentingViewController != nil
        #elseif os(OSX)
        let alert = NSAlert()
        alert.alertStyle = next.style == .failure ? .warning : .informational
        alert.messageText = next.title
        alert.informativeText = next.message ?? ""
        if !next.blocks.isEmpty {
            alert.accessoryView = self.makeAccessoryView(next.blocks)
        }
        // the buttons, with what they do
        var choices: [Alert.Choice] = [next.action == nil ? .close : .action]
        alert.addButton(withTitle: next.button)
        if next.action != nil {
            alert.addButton(withTitle: "Close") // the action is a choice
            choices.append(.close)
        }
        if let secondaryButton = next.secondaryButton {
            alert.addButton(withTitle: secondaryButton)
            choices.append(.secondaryAction)
        }
        self.isShowingAlert = true
        let index = alert.runModal().rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
        closed(choices.indices.contains(index) ? choices[index] : .close)
        #endif
    }
    
    #if os(OSX)
    /// The texts of an alert, which can be long, into a view which scrolls.
    func makeAccessoryView(_ blocks: [Alert.Block]) -> NSView {
        let text = NSMutableAttributedString()
        for block in blocks {
            if text.length > 0 {
                text.append(NSAttributedString(string: "\n\n"))
            }
            text.append(NSAttributedString(string: block.title.uppercased() + "\n", attributes: [
                .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
                .foregroundColor: NSColor.secondaryLabelColor
            ]))
            text.append(NSAttributedString(string: block.text, attributes: [
                .font: NSFont.userFixedPitchFont(ofSize: 11) ?? NSFont.systemFont(ofSize: 11),
                .foregroundColor: NSColor.labelColor
            ]))
        }
        let lines = text.string.components(separatedBy: "\n").count
        let scrollView = NSTextView.scrollableTextView()
        scrollView.frame = NSRect(x: 0, y: 0, width: 420, height: min(260, 40 + 16 * CGFloat(lines)))
        scrollView.borderType = .bezelBorder
        if let textView = scrollView.documentView as? NSTextView {
            textView.isEditable = false
            textView.textContainerInset = NSSize(width: 6, height: 8)
            textView.textStorage?.setAttributedString(text)
        }
        return scrollView
    }
    #endif
    
    // MARK: sessions
    
    /// The sign-in of a service succeeded: keep its session, save it and display it.
    func didSignIn(name: String?, credential: OAuthSwiftCredential, extras: [String: String] = [:]) {
        guard let service = name, let oauthswift = self.oauthswift else {
            return
        }
        self.sessions[service] = Session(credential: credential, oauthswift: oauthswift, extras: extras, isRestored: false)
        services.updateService(service, dico: ["authentified": "1"])
        self.saveSession(service)
        self.reloadServices()
        #if os(iOS)
        self.endSignIn() // the screen of the service displays the session
        #else
        self.showSession(service)
        #endif
    }
    
    /// Save the tokens of a service, and the key of DPoP: the tokens are bound to it, they cannot be used without it.
    /// It is done after the sign-in, and after the requests because the tokens can be renewed by them.
    func saveSession(_ service: String) {
        guard let session = self.sessions[service] else {
            return
        }
        var saved = SavedSession(credential: session.credential, extras: session.extras)
        if #available(iOS 13.0, macOS 10.15, *), let signer = session.credential.dpopSigner as? OAuthSwiftDPoPP256Signer {
            saved.dpopKey = signer.rawRepresentation
        }
        session.isSaved = SessionStore.save(saved, service: service)
    }
    
    /// Read the saved sessions when the application is launched: the services are signed in without their sign-in page.
    func restoreSessions() {
        for (service, saved) in SessionStore.loadAll() {
            guard let parameters = services[service] else {
                continue // not a service of this version of the demo
            }
            let credential = saved.credential
            if #available(iOS 13.0, macOS 10.15, *), let key = saved.dpopKey {
                // the key which requested the tokens, see SessionStore
                credential.dpopSigner = try? OAuthSwiftDPoPP256Signer(rawRepresentation: key)
            }
            
            // An object to do requests: only the tokens matter, the addresses are needed to sign in or to renew a token
            let oauthswift: OAuthSwift
            switch credential.version {
            case .oauth1:
                oauthswift = OAuth1Swift(consumerKey: credential.consumerKey, consumerSecret: credential.consumerSecret,
                                         requestTokenUrl: "", authorizeUrl: "", accessTokenUrl: "")
            case .oauth2:
                oauthswift = OAuth2Swift(consumerKey: credential.consumerKey, consumerSecret: credential.consumerSecret,
                                         authorizeUrl: parameters["authorizeUrl"] ?? "", accessTokenUrl: parameters["accessTokenUrl"] ?? "",
                                         responseType: "code")
            }
            oauthswift.client = OAuthSwiftClient(credential: credential)
            
            self.sessions[service] = Session(credential: credential, oauthswift: oauthswift, extras: saved.extras, isRestored: true)
            // the key and the secret of the application are the ones of the tokens
            services.updateService(service, dico: ["authentified": "1", "consumerKey": credential.consumerKey, "consumerSecret": credential.consumerSecret])
        }
    }
    
    func signOut(_ service: String) {
        self.sessions[service] = nil
        SessionStore.delete(service: service)
        services.updateService(service, dico: ["authentified": ""])
        self.reloadServices()
        self.endSignIn()
    }
    
    /// The tokens of a service which is signed in.
    func makeSessionAlert(_ service: String) -> Alert? {
        guard let credential = self.sessions[service]?.credential else {
            return nil
        }
        var alert = Alert(style: .success, title: service, message: "Signed in")
        alert.blocks.append(Alert.Block(title: "Token", text: credential.oauthToken))
        if !credential.oauthTokenSecret.isEmpty {
            alert.blocks.append(Alert.Block(title: "Token secret", text: credential.oauthTokenSecret))
        }
        if !credential.oauthRefreshToken.isEmpty {
            alert.blocks.append(Alert.Block(title: "Refresh token", text: credential.oauthRefreshToken))
        }
        if let tokenType = credential.oauthTokenType {
            alert.blocks.append(Alert.Block(title: "Token type", text: tokenType)) // recorded with DPoP only
        }
        return alert
    }
    
    /// Show the tokens of a service. On macOS it is the place to do the test request and to sign out,
    /// on iOS the screen of the service has buttons for them.
    func showSession(_ service: String) {
        guard var alert = self.makeSessionAlert(service) else {
            return
        }
        #if os(OSX)
        if self.testRequest(service: service) != nil {
            alert.button = "Test Request"
            alert.action = { [unowned self] in self.runTest(service) }
        }
        alert.secondaryButton = "Sign Out"
        alert.secondaryAction = { [unowned self] in self.signOut(service) }
        #endif
        self.show(alert)
    }
    
    func runTest(_ service: String) {
        guard let test = self.testRequest(service: service) else {
            return
        }
        self.testedService = service
        test()
    }
    
    /// The request which checks that the tokens of a service work, if the demo has one for this service.
    /// It works the same way after the sign-in and with tokens read from the Keychain.
    /// The names are the ones of `doOAuth(service:parameters:)`.
    func testRequest(service: String) -> (() -> Void)? {
        guard let session = self.sessions[service] else {
            return nil
        }
        let parameters = services[service] ?? [:]
        let credential = session.credential
        switch (service, session.oauthswift) {
        case ("Twitter", let oauthswift as OAuth1Swift): return { self.testTwitter(oauthswift) }
        case ("Flickr", let oauthswift as OAuth1Swift): return { self.testFlickr(oauthswift, consumerKey: credential.consumerKey) }
        case ("Github", let oauthswift as OAuth2Swift): return { self.testGithub(oauthswift) }
        case ("Instagram", let oauthswift as OAuth2Swift): return { self.testInstagram(oauthswift) }
        case ("Fitbit2", let oauthswift as OAuth2Swift): return { self.testFitbit2(oauthswift) }
        case ("Withings", let oauthswift as OAuth1Swift): return { self.testWithings(oauthswift, userId: session.extras["userid"] ?? "") }
        case ("Withings2", let oauthswift as OAuth2Swift): return { self.testWithings2(oauthswift, userId: session.extras["userid"] ?? "") }
        case ("Linkedin", let oauthswift as OAuth1Swift): return { self.testLinkedin(oauthswift) }
        case ("Linkedin2", let oauthswift as OAuth2Swift): return { self.testLinkedin2(oauthswift) }
        case ("Dropbox", let oauthswift as OAuth2Swift): return { self.testDropbox(oauthswift) }
        case ("Dribbble", let oauthswift as OAuth2Swift): return { self.testDribbble(oauthswift) }
        case ("BitBucket", let oauthswift as OAuth1Swift): return { self.testBitBucket(oauthswift) }
        case ("GoogleDrive", let oauthswift as OAuth2Swift): return { self.testGoogle(oauthswift) }
        case ("Intuit", let oauthswift as OAuth1Swift): return { self.testIntuit(oauthswift, serviceParameters: parameters) }
        case ("Tumblr", let oauthswift as OAuth1Swift): return { self.testTumblr(oauthswift, serviceParameters: parameters) }
        case ("Facebook", let oauthswift as OAuth2Swift): return { self.testFacebook(oauthswift) }
        case ("Trello", let oauthswift as OAuth1Swift): return { self.testTrello(oauthswift) }
        case ("Buffer", let oauthswift as OAuth2Swift): return { self.testBuffer(oauthswift) }
        case ("Goodreads", let oauthswift as OAuth1Swift): return { self.testGoodreads(oauthswift) }
        case ("Typetalk", let oauthswift as OAuth2Swift): return { self.testTypetalk(oauthswift) }
        case ("SoundCloud", let oauthswift as OAuth2Swift): return { self.testSoundCloud(oauthswift, credential.oauthToken) }
        case ("Twitch", let oauthswift as OAuth2Swift): return { self.testTwitch(oauthswift, credential.oauthToken) }
        case ("Reddit", let oauthswift as OAuth2Swift): return { self.testReddit(oauthswift, credential.oauthToken) }
        case (_, let oauthswift as OAuth2Swift) where service.hasSuffix("DPoP"):
            let resourceUrl = parameters["resourceUrl"] ?? ""
            return resourceUrl.isEmpty ? nil : { self.testDPoP(oauthswift, resourceUrl) }
        default:
            return nil
        }
    }
    
    /// Show the response of a test request: a string, some data or a json object.
    func showTestResult(_ result: Any?) {
        let text = self.testResultText(result)
        print(text)
        self.testedService.map { self.saveSession($0) }
        self.endTest()
        self.show(Alert(style: .success, title: "Test request", message: "The request succeeded",
                        blocks: [Alert.Block(title: "Response", text: self.alertText(text))]))
    }
    
    /// Show why the authorization failed.
    func showErrorAlert(name: String?, error: OAuthSwiftError) {
        print(error.description)
        self.endSignIn()
        self.show(self.makeAlert(title: "\(name ?? "Service") failed", error: error))
    }
    
    func showTestError(_ error: OAuthSwiftError) {
        print(error)
        self.testedService.map { self.saveSession($0) }
        self.endTest()
        self.show(self.makeAlert(title: "Test request failed", error: error))
    }
    
    /// What went wrong in a few words, and the response of the server if there is one.
    /// The whole error, with the headers of the response, is in the console.
    func makeAlert(title: String, error: OAuthSwiftError) -> Alert {
        var alert = Alert(style: .failure, title: title)
        switch error {
        case .cancelled:
            // not a failure: the user closed the sign-in page
            alert.style = .info
            alert.title = "Cancelled"
            alert.message = "The sign-in was cancelled."
        case .requestError(let underlying, _), .authorizationPending(let underlying, _),
             .slowDown(let underlying, _), .accessDenied(let underlying, _):
            let nsError = underlying as NSError
            if (100..<600).contains(nsError.code) && nsError.domain != NSURLErrorDomain {
                alert.message = "The server answered with the status \(nsError.code)."
            } else {
                alert.message = nsError.localizedDescription
            }
            if let body = nsError.userInfo["Response-Body"] as? String, !body.isEmpty {
                alert.blocks.append(Alert.Block(title: "Response", text: self.alertText(self.testResultText(body))))
            }
        case .serverError(let message):
            alert.message = "The server returned an error."
            alert.blocks.append(Alert.Block(title: "Error", text: self.alertText(message)))
        case .configurationError(let message), .requestCreation(let message):
            alert.message = message
        case .stateNotEqual:
            alert.message = "The state of the response is not the one of the request."
        case .missingState:
            alert.message = "The response has no state."
        case .missingToken:
            alert.message = "The response has no token."
        default:
            alert.message = error.description
        }
        return alert
    }
    
    func testResultText(_ result: Any?) -> String {
        var object: Any? = result
        if let string = result as? String {
            object = string.data(using: .utf8)
        }
        if let data = object as? Data {
            guard let json = try? JSONSerialization.jsonObject(with: data, options: []) else {
                return String(data: data, encoding: .utf8) ?? "\(data)"
            }
            object = json
        }
        guard let json = object else {
            return "no json response"
        }
        var options: JSONSerialization.WritingOptions = .prettyPrinted
        if #available(iOS 13.0, macOS 10.15, *) {
            options.insert(.withoutEscapingSlashes) // "America/Los_Angeles", not "America\/Los_Angeles"
        }
        if JSONSerialization.isValidJSONObject(json),
            let data = try? JSONSerialization.data(withJSONObject: json, options: options),
            let string = String(data: data, encoding: .utf8) {
            return string
        }
        return "\(json)"
    }
    
    /// The whole text is in the console, an alert displays only the beginning of a long one.
    func alertText(_ text: String) -> String {
        let limit = 4000
        return text.count > limit ? String(text.prefix(limit)) + "\n…" : text
    }
    
    /// Display the new state of the services.
    func reloadServices() {
        self.servicesTableView?.reloadData()
    }
    
    // MARK: handler
    
    func getURLHandler() -> OAuthSwiftURLHandlerType {
        guard let type = self.formData.data?.handlerType else {
            return OAuthSwiftOpenURLExternally.sharedInstance
        }
        switch type {
        case .external :
            return OAuthSwiftOpenURLExternally.sharedInstance
        case .`internal`:
            if internalWebViewController.parent == nil {
                self.addChild(internalWebViewController)
            }
            return internalWebViewController
        case .safari:
            #if os(iOS)
            if #available(iOS 9.0, *) {
                let handler = SafariURLHandler(viewController: self, oauthSwift: self.oauthswift!)
                handler.presentCompletion = {
                    print("Safari presented")
                }
                handler.dismissCompletion = {
                    print("Safari dismissed")
                }
                handler.delegate = self // to know when it is closed without signing in
                handler.factory = { url in
                    let controller = SFSafariViewController(url: url)
                    // Customize it, for instance
                    if #available(iOS 10.0, *) {
                        //  controller.preferredBarTintColor = UIColor.red
                    }
                    return controller
                }
                
                return handler
            }
            #endif
            return OAuthSwiftOpenURLExternally.sharedInstance
        case .asWeb:
            #if os(iOS)
            if #available(iOS 13.0, tvOS 13.0, *) {
                return ASWebAuthenticationURLHandler(callbackUrlScheme: "oauth-swift://oauth-callback/", presentationContextProvider: self)
            }
            #endif
            return OAuthSwiftOpenURLExternally.sharedInstance
        }

        #if os(OSX)
        // a better way is
        // - to make this ViewController implement OAuthSwiftURLHandlerType and assigned in oauthswift object
        /* return self */
        // - have an instance of WebViewController here (I) or a segue name to launch (S)
        // - in handle(url)
        //    (I) : affect url to WebViewController, and  self.presentViewControllerAsModalWindow(self.webViewController)
        //    (S) : affect url to a temp variable (ex: urlForWebView), then perform segue
        /* performSegueWithIdentifier("oauthwebview", sender:nil) */
        //         then override prepareForSegue() to affect url to destination controller WebViewController
        
        #endif
    }
    //(I)
    //let webViewController: WebViewController = internalWebViewController
    //(S)
    //var urlForWebView:?URL = nil
    
    
    override func prepare(for segue: OAuthStoryboardSegue, sender: Any?) {
        if segue.identifier == Storyboards.Main.formSegue {
            #if os(OSX)
            let controller = segue.destinationController as? FormViewController
            #else
            let controller = segue.destination as? FormViewController
            #endif
            // Fill the controller
            if let controller = controller {
                controller.delegate = self
            }
        }
        
        super.prepare(for: segue, sender: sender)
    }
    
}

public typealias Queue = DispatchQueue
// MARK: - Table

#if os(iOS)
extension ViewController: UITableViewDelegate, UITableViewDataSource {
    // MARK: UITableViewDataSource
    
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return services.keys.count
    }
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "Service") ?? UITableViewCell(style: .value1, reuseIdentifier: "Service")
        let service = services.keys[indexPath.row]
        let state = ServiceState(service)
        
        // The state is given by the color and by a few words or a symbol
        var content = UIListContentConfiguration.valueCell()
        content.text = service
        content.textProperties.color = state.color
        content.secondaryText = state.text
        content.secondaryTextProperties.color = .secondaryLabel
        cell.contentConfiguration = content
        if state == .signedIn {
            let checkmark = UIImageView(image: UIImage(systemName: "checkmark.circle.fill"))
            checkmark.tintColor = Theme.signedIn
            cell.accessoryView = checkmark
        } else {
            cell.accessoryView = nil
            cell.accessoryType = .disclosureIndicator
        }
        return cell
    }
    
    func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        return "Choose a service to enter the key and the secret of your application, then sign in."
    }
    
    // MARK: UITableViewDelegate
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let service: String = services.keys[indexPath.row]
        
        self.showService(service)
        tableView.deselectRow(at: indexPath, animated:true)
    }
}
#elseif os(OSX)
extension ViewController: NSTableViewDataSource, NSTableViewDelegate {
    // MARK: NSTableViewDataSource
    
    func numberOfRows(in tableView: NSTableView) -> Int {
        return services.keys.count
    }
    
    func tableView(_ tableView: NSTableView, objectValueFor tableColumn: NSTableColumn?, row: Int) -> Any? {
        return services.keys[row]
    }
    
    // MARK: NSTableViewDelegate
    
    func tableView(_ tableView: NSTableView, didAdd rowView: NSTableRowView, forRow row: Int) {
        self.servicesTableView = tableView
        let state = ServiceState(services.keys[row])
        let textField = (rowView.view(atColumn: 0) as? NSTableCellView)?.textField
        textField?.textColor = state.color
        if let text = state.text {
            textField?.toolTip = text
        }
    }
    
    func tableViewSelectionDidChange(_ notification: Notification) {
        if let tableView = notification.object as? NSTableView {
            let row = tableView.selectedRow
            if  row != -1 {
                let service: String = services.keys[row]
                
                
                if self.sessions[service] != nil {
                    // signed in: its tokens, with the test request and the sign-out
                    self.showSession(service)
                } else {
                    DispatchQueue.global(qos: .background).async {
                        self.doAuthService(service: service)
                    }
                }
                tableView.deselectRow(row)
            }
        }
    }
}
#endif

#if os(iOS)
import SafariServices
#if canImport(AuthenticationServices)
import AuthenticationServices
#endif
@available(iOS 13.0, tvOS 13.0, macCatalyst 13.0, *)
extension ViewController: ASWebAuthenticationPresentationContextProviding {
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        return UIApplication.shared.topWindow ?? ASPresentationAnchor()
    }
}
#endif

#if os(iOS)
extension ViewController: SFSafariViewControllerDelegate {
    func safariViewControllerDidFinish(_ controller: SFSafariViewController) {
        // "Done" was pressed: the sign-in was given up
        self.endSignIn()
    }
}
#endif

struct FormViewControllerData {
    var key: String
    var secret: String
    var handlerType: URLHandlerType
}

extension ViewController: FormViewControllerDelegate {
    
    var key: String? { return self.currentParameters["consumerKey"] }
    var secret: String? {return self.currentParameters["consumerSecret"] }
    
    func didValidate(key: String?, secret: String?, handlerType: URLHandlerType) {
        let data = FormViewControllerData(key: key ?? "", secret: secret ?? "", handlerType: handlerType)
        #if os(iOS)
        // The screen of the service stays displayed: the sign-in page comes next, and leads back to it
        guard let service = self.currentService else {
            return
        }
        guard !data.key.isEmpty else {
            self.endSignIn()
            self.showAlertView(title: "The key is empty", message: "Enter the key and the secret of your application for \(service).")
            return
        }
        self.formData.data = data // the way to open the sign-in page, see getURLHandler()
        // what was typed is kept while the application runs
        services.updateService(service, dico: ["consumerKey": data.key, "consumerSecret": data.secret])
        self.reloadServices()
        
        var parameters = services[service] ?? [:]
        parameters["name"] = service
        self.oauthswift?.cancel() // a sign-in which did not end
        self.didReceiveCallback = false
        self.doOAuth(service: service, parameters: parameters)
        #else
        self.dismissForm()
        self.formData.publish(data: data)
        #endif
    }
    
    func didCancel() {
        self.dismissForm()
        
        self.formData.cancel()
    }
    
    /// The sign-in ended, or was given up: the screen of the service can start another one.
    func endSignIn() {
        #if os(iOS)
        self.serviceViewController?.endSignIn()
        #endif
    }
    
    func endTest() {
        #if os(iOS)
        Queue.main.async { [weak self] in
            self?.serviceViewController?.endTest()
        }
        #endif
    }
    
    func dismissForm() {
        #if os(iOS)
        // the form is the screen of the service: it is left with its back button
        #endif
    }
}

// Little utility class to wait on data
class Semaphore<T> {
    let segueSemaphore = DispatchSemaphore(value: 0)
    var data: T?
    
    func waitData(timeout: DispatchTime? = nil) -> T? {
        if let timeout = timeout {
            let _ = segueSemaphore.wait(timeout: timeout) // wait user
        } else {
            segueSemaphore.wait()
        }
        return data
    }
    
    func publish(data: T) {
        self.data = data
        segueSemaphore.signal()
    }
    
    func cancel() {
        segueSemaphore.signal()
    }
}

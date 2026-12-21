//
//  NavigationController.swift
//  OAuthSwift
//
//  Created by phimage on 25/07/16.
//  Copyright © 2016 Dongri Jin. All rights reserved.
//
#if os(iOS)
import UIKit

class NavigationController: UINavigationController {

    override func viewDidLoad() {
        super.viewDidLoad()

        self.navigationBar.prefersLargeTitles = true
        // The bar comes from the storyboard without margins: follow the margins of the screen,
        // the large title is aligned on them
        self.navigationBar.preservesSuperviewLayoutMargins = true
    }

    override func didReceiveMemoryWarning() {
        super.didReceiveMemoryWarning()
        // Dispose of any resources that can be recreated.
    }
    

    /*
    // MARK: - Navigation

    // In a storyboard-based application, you will often want to do a little preparation before navigation
    override func prepareForSegue(segue: UIStoryboardSegue, sender: AnyObject?) {
        // Get the new view controller using segue.destinationViewController.
        // Pass the selected object to the new view controller.
    }
    */

}
#endif

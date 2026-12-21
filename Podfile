use_frameworks!

target 'OAuthSwiftTests' do
    platform :osx, '14.0'

    pod 'Swifter', :git => 'https://github.com/httpswift/swifter.git'
    pod 'Erik', :git => 'https://github.com/phimage/Erik.git'
    pod 'Kanna', :git => 'https://github.com/tid-kijyun/Kanna.git'

end

# The pods declare old deployment targets which recent Xcode versions refuse: build them for the one of the tests
post_install do |installer|
    installer.pods_project.targets.each do |target|
        target.build_configurations.each do |config|
            config.build_settings['MACOSX_DEPLOYMENT_TARGET'] = '14.0'
        end
    end
end

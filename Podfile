source 'https://cdn.cocoapods.org/'
platform :ios, '17.0'
project 'Lugglyph.xcodeproj'

target 'Lugglyph' do
  pod 'AMap3DMap', '11.3.300'
end

post_install do |installer|
  installer.pods_project.targets.each do |target|
    target.build_configurations.each do |config|
      config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '17.0'
    end
  end
end

# Gaode ships an arm64 device archive, not an arm64 Simulator slice.
post_integrate do |installer|
  Dir.glob(installer.sandbox.root.join('Target Support Files', '**', '*.xcconfig')).each do |path|
    contents = File.read(path).gsub(/^EXCLUDED_ARCHS\[sdk=iphonesimulator\*\].*\n/, '')
    if File.basename(path).start_with?('Pods-Lugglyph.')
      contents.gsub!(/^(OTHER_LDFLAGS|FRAMEWORK_SEARCH_PATHS) =/, '\1[sdk=iphoneos*] =')
    end
    File.write(path, contents)
  end
end

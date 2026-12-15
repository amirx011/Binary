#
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html.
# Run `pod lib lint real_estate_ffi.podspec` to validate before publishing.
#
Pod::Spec.new do |s|
  s.name             = 'real_estate_ffi'
  s.version          = '1.0.0'
  s.summary          = 'Iranian real-estate price-range classifier for Flutter.'
  s.description      = <<-DESC
Flutter FFI bindings for the Iranian real-estate price-range classifier.
Runs a self-contained XGBoost model without Python at runtime.
                       DESC
  s.homepage         = 'https://example.com/real-estate-price-prediction'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Real Estate Price Prediction' => 'dev@example.com' }

  # This will ensure the source files in Classes/ are included in the native
  # builds of apps using this FFI plugin. Podspec does not support relative
  # paths, so Classes contains a forwarder C file that relatively imports
  # `../src/*` so that the C sources can be shared among all target platforms.
  s.source           = { :path => '.' }
  s.source_files = 'Classes/**/*'
  s.dependency 'Flutter'
  s.platform = :ios, '15.0'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = {
    'DEFINES_MODULE' => 'YES',
    'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386',
    'GCC_PREPROCESSOR_DEFINITIONS' => '$(inherited) RE_SHARED=1 RE_BUILDING_LIBRARY=1',
  }
  s.swift_version = '5.0'
end

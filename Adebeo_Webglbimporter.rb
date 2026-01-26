  Sketchup::require 'sketchup'
  Sketchup::require 'extensions'
  Sketchup::require 'json'
  # Create the extension.


  current_path = __dir__.dup
  current_path.force_encoding('UTF-8') if current_path.respond_to?(:force_encoding)

  extension_file = __FILE__.dup
  extension_file.force_encoding('UTF-8') if extension_file.respond_to?(:force_encoding)

  module Adebeo
    module Webglbimporter
      VERSION = "1.1"
      PLUGIN = self
      LH = LanguageHandler.new("messages.strings").freeze
    end
  end

  unless file_loaded?(extension_file)

    extension_path = File.join(current_path,"Adebeo_Webglbimporter","Adebeo_Webglbimporter.rb")

    if !File.exist? extension_path
      extension_path = File.join(current_path,"Adebeo_Webglbimporter","Adebeo_Webglbimporter.rbe")
    end

    ext = SketchupExtension.new('Webglbimporter',extension_path)
    # Attach some nice info.
    ext.creator     = 'Adebeo, Inc.'
    ext.version     = Adebeo::Webglbimporter::VERSION
    ext.copyright   = '2026 Adebeo'
    ext.description = 'Adebeo Import glb files from web'

    #SKETCHUP_CONSOLE.show

    # Register and load the extension on startup.
    Sketchup.register_extension ext, true
  end

=begin
0.0.0

=end

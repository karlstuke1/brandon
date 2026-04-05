#!/usr/bin/env ruby
require "pathname"
require "xcodeproj"

ROOT_DIR = Pathname.new(__dir__).join("..", "..").expand_path
PROJECT_PATH = (ARGV[0] && !ARGV[0].empty?) ? Pathname.new(ARGV[0]).expand_path : ROOT_DIR.join("app.xcodeproj")
RUNTIME_DIR = (ARGV[1] && !ARGV[1].empty?) ? Pathname.new(ARGV[1]).expand_path : ROOT_DIR.join("UnityRuntime")
TARGET_NAME = (ARGV[2] && !ARGV[2].empty?) ? ARGV[2] : "app"

abort("Xcode project not found: #{PROJECT_PATH}") unless PROJECT_PATH.exist?
abort("Unity runtime directory not found: #{RUNTIME_DIR}") unless RUNTIME_DIR.exist?

FRAMEWORK_PATH = RUNTIME_DIR.join("UnityFramework.framework")
DATA_PATH = RUNTIME_DIR.join("Data")

abort("Unity framework not found: #{FRAMEWORK_PATH}") unless FRAMEWORK_PATH.exist?
abort("Unity Data folder not found: #{DATA_PATH}") unless DATA_PATH.exist?

project = Xcodeproj::Project.open(PROJECT_PATH.to_s)
target = project.targets.find { |candidate| candidate.name == TARGET_NAME }
abort("Target not found: #{TARGET_NAME}") unless target

runtime_group = project.main_group["UnityRuntime"] || project.main_group.new_group("UnityRuntime", "UnityRuntime")

def ensure_file_reference(group, absolute_path)
  group_root = Pathname.new(group.real_path.to_s)
  relative_path = Pathname.new(absolute_path).relative_path_from(group_root).to_s
  basename = File.basename(absolute_path.to_s)
  existing = group.files.find do |file|
    file.path == relative_path ||
      file.real_path.to_s == absolute_path.to_s ||
      File.basename(file.path.to_s) == basename
  end
  if existing
    existing.path = relative_path
    existing.source_tree = "<group>"
    return existing
  end

  group.new_file(relative_path)
end

def build_phase_contains_ref?(build_phase, file_ref)
  build_phase.files_references.any? { |reference| reference&.uuid == file_ref.uuid }
end

framework_ref = ensure_file_reference(runtime_group, FRAMEWORK_PATH)
data_ref = ensure_file_reference(runtime_group, DATA_PATH)

unless build_phase_contains_ref?(target.frameworks_build_phase, framework_ref)
  target.frameworks_build_phase.add_file_reference(framework_ref, true)
end

embed_phase = target.copy_files_build_phases.find { |phase| phase.name == "Embed Frameworks" } ||
  target.new_copy_files_build_phase("Embed Frameworks")
embed_phase.symbol_dst_subfolder_spec = :frameworks

unless build_phase_contains_ref?(embed_phase, framework_ref)
  build_file = embed_phase.add_file_reference(framework_ref, true)
  build_file.settings = {
    "ATTRIBUTES" => [
      "CodeSignOnCopy",
      "RemoveHeadersOnCopy"
    ]
  }
end

unless build_phase_contains_ref?(target.resources_build_phase, data_ref)
  target.resources_build_phase.add_file_reference(data_ref, true)
end

target.build_configurations.each do |configuration|
  framework_search_paths = Array(configuration.build_settings["FRAMEWORK_SEARCH_PATHS"])
  framework_search_paths = framework_search_paths.flat_map { |value| value.is_a?(Array) ? value : [value] }.compact

  required_path = "$(PROJECT_DIR)/UnityRuntime"
  unless framework_search_paths.include?(required_path)
    framework_search_paths.unshift(required_path)
  end

  unless framework_search_paths.include?("$(inherited)")
    framework_search_paths.unshift("$(inherited)")
  end

  configuration.build_settings["FRAMEWORK_SEARCH_PATHS"] = framework_search_paths.uniq
end

project.save
puts "Installed Unity runtime references into #{PROJECT_PATH}"

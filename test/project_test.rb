require "minitest/autorun"
require "tmpdir"
require_relative "../lib/yaleo"

class ProjectTest < Minitest::Test
  def setup
    @directory = Dir.mktmpdir("yaleo")
    @project_path = File.join(@directory, "game")
  end

  def teardown
    FileUtils.remove_entry(@directory) if File.directory?(@directory)
  end

  def test_create_and_validate_project
    project = Yaleo::Project.create(@project_path, name: "First Game")
    assert_equal "First Game", project.name
    assert_empty project.validate
    assert File.file?(project.main_scene)
  end

  def test_create_3d_project
    project = Yaleo::Project.create(@project_path, name: "Three D", dimension: "3d")
    assert_equal "3d", project.data.dig("settings", "dimension")
  end

  def test_reject_existing_directory
    FileUtils.mkdir_p(@project_path)
    assert_raises(ArgumentError) do
      Yaleo::Project.create(@project_path, name: "Duplicate")
    end
  end

  def test_reject_invalid_dimension
    assert_raises(ArgumentError) do
      Yaleo::Project.create(@project_path, name: "Bad", dimension: "4d")
    end
  end

  def test_detect_missing_scene
    Yaleo::Project.create(@project_path, name: "Broken")
    File.delete(File.join(@project_path, "scenes", "main.json"))
    project = Yaleo::Project.new(@project_path)
    refute_empty project.validate
  end
end

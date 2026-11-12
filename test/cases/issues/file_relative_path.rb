# __FILE__ is the path of the converted file, so paths relative to the original file break
p File.read(File.join(File.dirname(__FILE__), "file_relative_path", "data.txt"))

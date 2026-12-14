# Loads an Essentials save with stand-in classes (defined on demand), so it can be edited and written back.
require_relative "../rmxp/stubs"
class RawUser; attr_accessor :cls, :data; def initialize(c, d); @cls = c; @data = d; end; end
def defclass(name, user: false)
  parts = name.split("::"); mod = Object
  parts.each_with_index do |n, i|
    if mod.const_defined?(n, false) then mod = mod.const_get(n, false)
    else
      k = i == parts.size - 1 ? Class.new : Module.new
      mod.const_set(n, k); mod = k
    end
  end
  if user
    nm = name
    mod.define_singleton_method(:_load) { |d| o = allocate; o.instance_variable_set(:@__raw, d); o }
    mod.define_method(:_dump) { |_l| @__raw }
  end
end
def load_save(path)
  bin = File.binread(path)
  loop do
    return Marshal.load(bin)
  rescue ArgumentError => e
    if e.message =~ /undefined class\/module (\S+)/ then defclass($1)
    elsif e.message =~ /class (\S+) needs to have method `_load'/ then defclass($1, user: true)
    else raise
    end
  rescue TypeError => e
    if e.message =~ /class (\S+) needs to have method `_load'/ then defclass($1, user: true)
    elsif e.message =~ /(\S+) does not refer to class/ then raise
    else raise
    end
  end
end

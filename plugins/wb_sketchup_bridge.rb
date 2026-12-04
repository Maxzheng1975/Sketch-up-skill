# frozen_string_literal: true
# WorkBuddy <-> SketchUp bridge plugin.
# Place in SketchUp's Plugins folder. Polls a queue directory for Ruby jobs,
# executes them in the SketchUp main process and writes JSON status files.
#
# Author: 郑釜 (Zheng Fu)
require 'sketchup.rb'
require 'json'
require 'fileutils'
require File.join(File.dirname(__FILE__), 'wb_bridge_config')

module WBBridge
  QUEUE = WBBridgeConfig::QUEUE.freeze
  HELPER = WBBridgeConfig::HELPER.freeze

  def self.poll
    return unless File.directory?(QUEUE)

    Dir.glob(File.join(QUEUE, '*.rb')).sort.each do |job|
      status = job.sub(/\.rb\z/, '.status.json')
      next if File.exist?(status)

      # Claim the job immediately so the next poll tick skips it.
      File.write(status, JSON.generate({ 'ok' => false, 'state' => 'running' }))
      begin
        load HELPER
        load job
      rescue Exception => e
        File.write(status, JSON.generate({
          'ok' => false,
          'error' => e.message,
          'backtrace' => (e.backtrace || []).first(10)
        }))
      end
    end
  rescue Exception => e
    File.write(File.join(QUEUE, '_bridge_error.log'),
               "#{Time.now}: #{e.message}\n#{e.backtrace&.first(5)&.join("\n")}\n", mode: 'a')
  end

  unless file_loaded?(__FILE__)
    FileUtils.mkdir_p(QUEUE)
    File.write(File.join(QUEUE, '_bridge_loaded.txt'), Time.now.to_s + ' pid=' + Process.pid.to_s)
    UI.start_timer(0.5, true) { poll }
    file_loaded(__FILE__)
  end
end

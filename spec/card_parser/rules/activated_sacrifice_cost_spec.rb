# frozen_string_literal: true

require "spec_helper"

RSpec.describe "activated abilities with 'Sacrifice a <thing>' costs" do
  %w[land token Treasure Food].each do |thing|
    it "accepts Sacrifice a #{thing}" do
      text = "Test Creature {1}\nCreature — Elf\nSacrifice a #{thing}: ~ gets +1/+1 until end of turn.\n1/1\n"
      source = Magic::CardGenerator.generate(Magic::CardParser.parse(text))
      expect(source).to include("Sacrifice a #{thing}")
    end
  end
end

# frozen_string_literal: true

require "spec_helper"

RSpec.describe "ward costs other than mana or life" do
  def source_for(line)
    Magic::CardGenerator.generate(Magic::CardParser.parse("Ward Tester {1}\nCreature — Elf\n#{line}\n1/1\n"))
  end

  {
    "Ward—Discard a card." => "ward discard: true",
    "Ward—Sacrifice two permanents." => "ward sacrifice_any: 2",
    "Ward—Sacrifice three nonland permanents." => "ward sacrifice_nonland: 3",
    "Ward—Sacrifice a Food." => 'ward sacrifice: "Food"'
  }.each do |line, dsl|
    it "renders #{line.inspect} as `#{dsl}`" do
      expect(source_for(line)).to include(dsl)
    end
  end
end

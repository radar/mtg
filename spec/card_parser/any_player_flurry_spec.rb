# frozen_string_literal: true

require "spec_helper"

RSpec.describe "second spell by any player" do
  it "triggers without a controller check" do
    source = Magic::CardGenerator.generate(
      Magic::CardParser.parse("Test Engine {2}{U}\nEnchantment\nWhenever a player casts their second spell each turn, proliferate.\n")
    )
    expect(source).to include("second_spell_this_turn?")
    expect(source).not_to include("you? &&")
  end
end

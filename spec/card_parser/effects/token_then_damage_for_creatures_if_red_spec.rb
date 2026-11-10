# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Effects::TokenThenDamageForCreaturesIfRed do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Cat Walker {1}{W}\nLegendary Planeswalker — Cat\n" \
      "0: Create a 2/1 white Cat Warrior creature token. When you do, if you control a red permanent other than ~, " \
      "he deals damage equal to the number of creatures you control to any target.\n" \
      "Loyalty: 3\n"
  end

  before do
    load_card(text)
    go_to_main_phase!
  end

  let(:walker) { Magic::Permanent.resolve_spell(game: game, owner: p1, card: Card("Parsed Cat Walker", owner: p1)) }

  def activate!
    p1.activate_loyalty_ability(ability: walker.loyalty_abilities[0])
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "creates a 2/1 Cat Warrior and offers no damage without another red permanent" do
    activate!

    expect(p1.creatures.map(&:name)).to eq(["Cat Warrior"])
    expect(game.choices).to be_empty
  end

  it "deals damage equal to the number of creatures you control with another red permanent" do
    ResolvePermanent("Goblin Arsonist", owner: p1)
    activate!

    expect(game.choices.size).to eq(1)
    game.resolve_choice!(target: p2)

    expect(p2.life).to eq(18)
  end

  it "does not count the walker itself as the red permanent" do
    walker
    activate!

    expect(game.choices).to be_empty
  end
end

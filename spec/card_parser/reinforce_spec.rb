# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser Reinforce" do
  include CardParserHelpers
  include_context "two player game"

  before do
    load_card("Test Strike {1}{G}\nInstant\nDestroy target creature with flying.\nReinforce 2—{2}{G}\n")
  end

  let!(:strike) { Card("Test Strike", owner: p1).tap { |card| p1.hand.add(card) } }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) }
  let(:ability) { strike.hand_abilities.first }

  it "discards the card and puts counters on target creature" do
    p1.add_mana(green: 3)
    p1.activate_ability(ability:) do |action|
      action.targeting(bears)
      action.pay_mana(generic: { green: 2 }, green: 1)
    end
    game.stack.resolve!
    game.settle!

    expect(p1.graveyard.cards).to include(strike)
    expect([bears.power, bears.toughness]).to eq([4, 4])
  end

  it "is only available from hand" do
    p1.hand.remove(strike)
    p1.graveyard.add(strike)

    expect(ability.requirements_met?).to be(false)
  end
end

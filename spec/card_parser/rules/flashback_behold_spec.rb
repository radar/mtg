# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Flashback—{1}{R}, Behold three Elementals." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Ember Rite {1}{R}
      Sorcery
      Flashback—{1}{R}, Behold three Elementals.
      Parsed Ember Rite deals 1 damage to any target.
    TEXT
  end

  let(:rite) { Card("Parsed Ember Rite", owner: p1) }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
    rite.move_to_graveyard!(p1)
  end

  it "costs {1}{R} to flash back" do
    action = cast_action_as(:flashback, player: p1, card: rite)
    expect(action.mana_cost).to eq(Magic::Costs::Mana.new(generic: 1, red: 1))
  end

  it "is illegal without three Elementals to behold" do
    2.times { ResolvePermanent("Shinestriker", owner: p1) }
    action = cast_action_as(:flashback, player: p1, card: rite)
    expect(action.illegal_reason).to match(/flashback requirements/)
  end

  it "is legal with three Elementals between the battlefield and hand" do
    2.times { ResolvePermanent("Shinestriker", owner: p1) }
    p1.hand.add(Card("Shinestriker", owner: p1))
    action = cast_action_as(:flashback, player: p1, card: rite)
    expect(action.illegal_reason).to be_nil
  end
end

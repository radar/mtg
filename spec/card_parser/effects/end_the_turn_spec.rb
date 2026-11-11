# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "End the turn." do
  include_context "two player game"
  include CardParserHelpers

  let(:text) { "Parsed Time Stop {4}{U}{U}\nInstant\nEnd the turn.\n" }
  let!(:card_class) { load_card(text) }
  let!(:nighthawk) { ResolvePermanent("Vampire Nighthawk", owner: p2) }
  let(:time_stop) { Card("Parsed Time Stop", owner: p1) }

  before { go_to_main_phase! }

  def shock(target)
    shock = Card("Shock", owner: p1)
    p1.hand.add(shock)
    p1.add_mana(red: 1)
    p1.cast(card: shock) { _1.pay_mana(red: 1).targeting(target) }
    shock
  end

  def cast_time_stop
    p1.hand.add(time_stop)
    p1.add_mana(blue: 6)
    p1.cast(card: time_stop) { _1.pay_mana(blue: 2, generic: { blue: 4 }) }
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "exiles the stack, itself included, and skips to the cleanup step, where damage wears off" do
    shock(nighthawk)
    game.stack.resolve_top!
    expect(nighthawk.damage).to eq(2)

    pending_shock = shock(p2)
    cast_time_stop
    game.stack.resolve_top!

    expect(game.stack).to be_empty
    expect(game.exile.cards).to include(pending_shock, time_stop)
    expect(p1.graveyard.cards.map(&:name)).not_to include("Parsed Time Stop")
    expect(p2.life).to eq(20)
    expect(current_turn.step).to eq("cleanup")
    expect(nighthawk.damage).to eq(0)
    expect(game.next_turn.active_player).to eq(p2)
  end
end

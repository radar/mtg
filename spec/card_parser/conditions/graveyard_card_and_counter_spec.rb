# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "At the beginning of your end step, if there is an Elf card in your graveyard and ~ has a -1/-1 counter on it, remove a -1/-1 counter from ~." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Safewright {1}{G}
      Creature — Elf Warrior
      At the beginning of your end step, if there is an Elf card in your graveyard and ~ has a -1/-1 counter on it, remove a -1/-1 counter from ~.
      3/3
    TEXT
  end
  let!(:safewright_class) do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
  end
  let!(:safewright) { ResolvePermanent("Parsed Safewright", owner: p1) }

  before { go_to_main_phase! }

  def minus_counters = safewright.counters.of_type(Magic::Counters::Minus1Minus1).count

  def end_turn
    current_turn.end!
    game.settle!
  end

  it "removes a counter with an Elf in the graveyard and a counter on it" do
    p1.graveyard.add(Card("Llanowar Elves", owner: p1))
    safewright.add_counter(Magic::Counters::Minus1Minus1, amount: 2)
    game.settle!
    end_turn

    expect(minus_counters).to eq(1)
  end

  it "does nothing without an Elf in the graveyard" do
    safewright.add_counter(Magic::Counters::Minus1Minus1, amount: 2)
    game.settle!
    end_turn

    expect(minus_counters).to eq(2)
  end

  it "does nothing without a counter" do
    p1.graveyard.add(Card("Llanowar Elves", owner: p1))
    end_turn

    expect(minus_counters).to eq(0)
    expect(game.stack.cards).to be_empty
  end
end

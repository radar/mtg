# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'When that creature dies this turn, create a 2/2 black and green Elf creature token.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Malice {B}\nInstant\nTarget creature you control gains deathtouch and lifelink until end of turn. When that creature dies this turn, create a 2/2 black and green Elf creature token.\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:other) { ResolvePermanent("Grizzly Bears", owner: p1) }

  def elves = p1.creatures.select { _1.type?("Elf") }

  def cast_malice
    card = Card("Parsed Malice", owner: p1)
    p1.hand.add(card)
    p1.add_mana(black: 1)
    p1.cast(card:) { |a| a.pay_mana(black: 1).targeting(bears) }
    game.stack.resolve!
  end

  it "grants deathtouch and lifelink" do
    cast_malice

    expect(bears.has_keyword?(Magic::Cards::Keywords::DEATHTOUCH)).to be(true)
    expect(bears.has_keyword?(Magic::Cards::Keywords::LIFELINK)).to be(true)
  end

  it "creates an Elf token when the target dies this turn" do
    cast_malice
    bears.destroy!
    game.settle!
    game.stack.resolve!

    expect(elves.count).to eq(1)
  end

  it "ignores other creatures dying" do
    cast_malice
    other.destroy!
    game.settle!
    game.stack.resolve!

    expect(elves).to be_empty
  end

  it "does nothing if the target dies on a later turn" do
    cast_malice
    current_turn.end!
    current_turn.cleanup!
    resolve_cleanup_discards!
    game.settle!
    bears.destroy!
    game.settle!
    game.stack.resolve!

    expect(elves).to be_empty
  end
end

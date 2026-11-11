# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Put a page counter on ~ costs and \"When there are four or more page counters on ~, exile it. If you do, you gain 4 life.\"" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Mazemind Tome {2}\nArtifact — Book\n" \
      "{T}, Put a page counter on this artifact: Scry 1.\n" \
      "{2}, {T}, Put a page counter on this artifact: Draw a card.\n" \
      "When there are four or more page counters on this artifact, exile it. If you do, you gain 4 life.\n"
  end

  before do
    load_card(text)
    go_to_main_phase!
  end

  let!(:tome) { ResolvePermanent("Parsed Mazemind Tome", owner: p1) }

  def pages = tome.counters.of_type(Magic::Counters::Page).count
  def scry = tome.activated_abilities.first
  def draw = tome.activated_abilities.last

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "is a Book artifact" do
    expect(tome.type?("Book")).to be(true)
    expect(tome.artifact?).to be(true)
  end

  it "puts a page counter on itself and scries 1" do
    p1.activate_ability(ability: scry)
    game.stack.resolve!
    expect(pages).to eq(1)
    expect(tome).to be_tapped
    expect(game.choices.last).to be_a(Magic::Choice::Scry)
  end

  it "puts a page counter on itself and draws a card for {2}" do
    p1.add_mana(colorless: 2)
    hand = p1.hand.count
    p1.activate_ability(ability: draw) { _1.pay_mana(generic: { colorless: 2 }) }
    game.stack.resolve!
    expect(pages).to eq(1)
    expect(p1.hand.count).to eq(hand + 1)
  end

  it "exiles itself and gains 4 life on the fourth page counter" do
    3.times do
      p1.activate_ability(ability: scry)
      game.stack.resolve!
      game.skip_choice!
      tome.untap!
    end
    expect(pages).to eq(3)
    expect(tome.zone).not_to be_nil

    p1.activate_ability(ability: scry)
    game.settle!
    game.stack.resolve! until game.stack.empty?
    game.skip_choice! while game.choices.any?

    expect(tome.card.zone).to be_exile
    expect(p1.life).to eq(24)
  end

  it "triggers only once while the trigger is waiting" do
    tome.add_counter(Magic::Counters::Page, amount: 4)
    tome.add_counter(Magic::Counters::Page)
    game.settle!
    game.stack.resolve! until game.stack.empty?

    expect(tome.card.zone).to be_exile
    expect(p1.life).to eq(24)
  end
end

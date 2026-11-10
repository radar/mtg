# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Rules::CastExileGainsOpponentDrawsOnLeaving do
  include_context "two player game"

  let(:text) do
    "Parsed Existence Thief {1}{G}\nCreature — Eldrazi\n" \
      "When you cast ~, exile up to one target noncreature, nonland permanent an opponent controls with mana value 4 or " \
      "less. If you do, ~ gains \"When ~ leaves the battlefield, target opponent draws a card.\"\n3/4\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedExistenceThief)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let(:thief) { Card("Parsed Existence Thief", owner: p1) }
  let!(:signet) { ResolvePermanent("Arcane Signet", owner: p2) }
  let!(:own_signet) { ResolvePermanent("Arcane Signet", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) }

  def cast_thief
    p1.add_mana(green: 2)
    p1.cast(card: thief) { _1.pay_mana(generic: { green: 1 }, green: 1) }
    game.stack.resolve!
  end

  def thief_permanent = p1.creatures.find { _1.name == "Parsed Existence Thief" }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "exiles a noncreature, nonland opponent permanent with mana value 4 or less when cast" do
    cast_thief
    game.resolve_choice!(target: signet)
    game.stack.resolve!
    game.settle!

    expect(game.exile.cards.map(&:name)).to include("Arcane Signet")
    expect(game.battlefield.permanents).to include(own_signet)
    expect(game.battlefield.permanents).not_to include(signet)
  end

  it "only offers legal targets" do
    cast_thief

    expect(game.choices.first.choices).to eq([signet])
  end

  it "makes target opponent draw when it leaves the battlefield after exiling something" do
    cast_thief
    game.resolve_choice!(target: signet)
    game.stack.resolve!
    game.settle!
    cards_before = p2.hand.items.size
    thief_permanent.destroy!
    game.settle!

    expect(p2.hand.items.size).to eq(cards_before + 1)
  end

  it "draws nothing on leaving when nothing was exiled" do
    cast_thief
    game.skip_choice!
    game.stack.resolve!
    game.settle!
    thief_permanent.destroy!
    game.settle!

    expect(game.choices).to be_empty
  end
end

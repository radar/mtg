# frozen_string_literal: true

require "spec_helper"

RSpec.describe "When you cast ~, choose one. If it was kicked, choose both instead." do
  include_context "two player game"

  let(:text) do
    "Parsed Depth Diver {1}{U}\nCreature — Eldrazi\nKicker {U}\n" \
      "When you cast this spell, choose one. If it was kicked, choose both instead.\n" \
      "• Return target creature to its owner's hand.\n" \
      "• Target player draws two cards, then discards a card.\n3/5\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedDepthDiver)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) }
  let(:card) { Card("Parsed Depth Diver", owner: p1).tap { p1.hand.add(_1) } }

  def cast(kicked:)
    p1.add_mana(blue: kicked ? 3 : 2)
    p1.cast(card:) do |action|
      action.pay_mana(blue: 1, generic: { blue: 1 })
      action.pay_kicker(blue: 1) if kicked
    end
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "offers one mode when not kicked" do
    cast(kicked: false)
    expect(game.choices.first).to be_a(Magic::Cards::ParsedDepthDiver::CastTrigger::ModeChoice)
  end

  it "bounces the creature with the first mode" do
    card
    hand_size = p1.hand.cards.size
    cast(kicked: false)
    game.resolve_choice!(mode: 0)
    game.settle!
    expect(p2.hand.cards.map(&:name)).to include("Grizzly Bears")
    expect(p1.hand.cards.size).to eq(hand_size - 1)
  end

  it "runs both modes when kicked" do
    card
    hand_size = p1.hand.cards.size
    cast(kicked: true)
    game.resolve_choice!(target: p1)
    game.settle!
    expect(p2.hand.cards.map(&:name)).to include("Grizzly Bears")
    expect(p1.hand.cards.size).to eq(hand_size + 1)
  end
end

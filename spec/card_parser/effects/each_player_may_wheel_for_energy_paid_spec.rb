# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Effects::EachPlayerMayWheelForEnergyPaid do
  include_context "two player game"

  let(:text) do
    "Parsed Energy Wheel {2}{R}\nSorcery\n" \
      "You get {E}{E}{E}, then you may pay any amount of {E}. Each player may exile their hand and draw a number of " \
      "cards equal to the amount of {E} paid this way. If seven or more {E} was paid this way, you may play cards you " \
      "own exiled this way until the end of your next turn.\n"
  end

  let(:spell) { Card("Parsed Energy Wheel", owner: p1).tap { p1.hand.add(_1) } }
  let!(:mine) { Card("Grizzly Bears", owner: p1).tap { p1.hand.add(_1) } }
  let!(:theirs) { Card("Grizzly Bears", owner: p2).tap { p2.hand.add(_1) } }

  before do
    unless Magic::Cards.const_defined?(:ParsedEnergyWheel)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  def cast!
    p1.add_mana(red: 3)
    p1.cast(card: spell) { |a| a.pay_mana(generic: { red: 2 }, red: 1) }
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "gives you three energy, then asks how much to pay" do
    cast!

    expect(p1.energy).to eq(3)
    expect(game.choices.first).to be_a(Magic::Choice::PayAnyEnergy)
  end

  it "lets each player exile their hand and draw that many cards" do
    cast!
    game.resolve_choice!(amount: 2)
    game.resolve_choice!
    game.resolve_choice!
    game.settle!

    expect(p1.energy).to eq(1)
    expect([mine.zone, theirs.zone]).to all(be_exile)
    expect(p1.hand.count).to eq(2)
    expect(p2.hand.count).to eq(2)
  end

  it "asks you first and your opponent second" do
    cast!
    game.resolve_choice!(amount: 1)

    expect(game.choices.first.chooser).to eq(p1)
    game.skip_choice!
    expect(game.choices.first.chooser).to eq(p2)
  end

  it "leaves a hand alone when that player declines" do
    cast!
    game.resolve_choice!(amount: 2)
    game.resolve_choice!
    game.skip_choice!
    game.settle!

    expect(mine.zone).to be_exile
    expect(theirs.zone).to be_hand
  end

  it "draws nothing and keeps all energy when you decline to pay" do
    cast!
    3.times { game.skip_choice! }
    game.settle!

    expect(p1.energy).to eq(3)
    expect([mine.zone, theirs.zone]).to all(be_hand)
  end

  context "when seven or more energy was paid" do
    before do
      p1.add_counter("energy", amount: 4)
      cast!
      game.resolve_choice!(amount: 7)
      game.resolve_choice!
      game.resolve_choice!
      game.settle!
    end

    it "lets you play your exiled cards, but not your opponent's" do
      expect(game.play_permissions.permits?(mine, p1)).to be(true)
      expect(game.play_permissions.permits?(theirs, p2)).to be(false)
    end

    it "lasts until the end of your next turn" do
      2.times { game.next_turn }
      expect(game.play_permissions.permits?(mine, p1)).to be(true)
      game.next_turn
      expect(game.play_permissions.permits?(mine, p1)).to be(false)
    end
  end

  it "grants no permission when fewer than seven energy was paid" do
    p1.add_counter("energy", amount: 3)
    cast!
    game.resolve_choice!(amount: 6)
    game.resolve_choice!
    game.skip_choice!
    game.settle!

    expect(game.play_permissions.permits?(mine, p1)).to be(false)
  end
end

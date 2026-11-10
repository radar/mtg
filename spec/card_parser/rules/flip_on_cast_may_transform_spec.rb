# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Whenever you cast an instant or sorcery spell during your turn, flip a coin. If you lose the flip, ~ deals 1 damage to you. If you win the flip, you may exile ~. If you do, return him to the battlefield transformed under his owner's control." do
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Flipper {1}{R}
      Legendary Creature — Human Wizard
      Whenever you cast an instant or sorcery spell during your turn, flip a coin. If you lose the flip, ~ deals 1 damage to you. If you win the flip, you may exile ~. If you do, return him to the battlefield transformed under his owner's control.
      1/3
      ----
      Parsed Prodigy
      Color Indicator: Blue and red
      Legendary Creature — Human Wizard
      3/3
    TEXT
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedFlipper)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:flipper) { ResolvePermanent("Parsed Flipper", owner: p1) }

  def cast_bolt(player = p1)
    bolt = Card("Lightning Bolt", owner: player)
    player.hand.add(bolt)
    game.tick!
    player.add_mana(red: 1)
    player.cast(card: bolt) { |a| a.pay_mana(red: 1); a.targeting(p2) }
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "deals 1 damage to you on a lost flip" do
    allow(p1).to receive(:flip_coin!).and_return(false)
    cast_bolt

    expect(p1.life).to eq(19)
  end

  it "may exile and return it transformed on a won flip" do
    allow(p1).to receive(:flip_coin!).and_return(true)
    cast_bolt
    game.resolve_choice!
    game.settle!

    expect(game.battlefield.controlled_by(p1).map(&:name)).to eq(["Parsed Prodigy"])
  end

  it "may decline on a won flip" do
    allow(p1).to receive(:flip_coin!).and_return(true)
    cast_bolt
    game.skip_choice!
    game.settle!

    expect(game.battlefield.controlled_by(p1).map(&:name)).to eq(["Parsed Flipper"])
  end

  it "ignores spells that are not instants or sorceries" do
    expect(p1).not_to receive(:flip_coin!)
    creature = Card("Grizzly Bears", owner: p1)
    p1.hand.add(creature)
    game.tick!
    p1.add_mana(green: 2)
    p1.cast(card: creature) { |a| a.pay_mana(generic: { green: 1 }, green: 1) }
    game.settle!

    expect(p1.life).to eq(20)
  end
end

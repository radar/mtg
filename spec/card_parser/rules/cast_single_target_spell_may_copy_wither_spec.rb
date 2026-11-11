# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Whenever you cast an instant or sorcery spell with a single target, you may copy it. If you do, those spells gain wither." do
  include_context "two player game"

  let(:text) do
    "Parsed Copy Wyrm {3}{R}{R}\nCreature — Dragon\n" \
      "Whenever you cast an instant or sorcery spell with a single target, you may copy it. If you do, those spells gain wither. You may choose new targets for the copy.\n6/6\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedCopyWyrm)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  before { go_to_main_phase! }

  let!(:wyrm) { ResolvePermanent("Parsed Copy Wyrm", owner: p1) }

  def cast_bolt_at(target, player: p1)
    bolt = Card("Lightning Bolt", owner: player)
    player.hand.add(bolt)
    player.add_mana(red: 1)
    player.cast(card: bolt) { _1.pay_mana(red: 1).targeting(target) }
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "copies the spell and both gain wither" do
    victim = ResolvePermanent("Courser Of Kruphix", owner: p2)
    cast_bolt_at(victim)
    game.resolve_choice!
    game.skip_choice!
    game.stack.resolve!

    expect(victim.counters.of_type(Magic::Counters::Minus1Minus1).count).to eq(6)
    expect(victim.damage).to eq(0)
  end

  it "lets the copy choose a new target" do
    victim = ResolvePermanent("Courser Of Kruphix", owner: p2)
    cast_bolt_at(victim)
    game.resolve_choice!
    game.resolve_choice!
    game.resolve_choice!(target: p2)
    game.stack.resolve!

    expect(p2.life).to eq(17)
    expect(victim.counters.of_type(Magic::Counters::Minus1Minus1).count).to eq(3)
  end

  it "declining copies nothing and gives no wither" do
    cast_bolt_at(p2)
    game.skip_choice!
    game.stack.resolve!

    expect(p2.life).to eq(17)
  end

  it "doesn't trigger for the opponent's spells" do
    go_to_main_phase_for!(p2)
    cast_bolt_at(p1, player: p2)

    expect(game.choices).to be_empty
  end
end

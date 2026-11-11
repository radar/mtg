# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Whenever ~ attacks, you may cast a spell from among cards you own in exile with dream counters on them without paying its mana cost." do
  include_context "two player game"

  let(:text) do
    "Parsed Dream Caster {2}{R}{R}\nCreature — Giant Wizard\n" \
      "Whenever ~ attacks, you may cast a spell from among cards you own in exile with dream counters on them without paying its mana cost.\n4/4\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedDreamCaster)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  before { go_to_main_phase! }

  let!(:caster) { ResolvePermanent("Parsed Dream Caster", owner: p1) }

  def exiled_bolt
    bolt = Card("Lightning Bolt", owner: p1)
    p1.hand.add(bolt)
    game.exile.add(bolt)
    bolt.dream_counter = true
    bolt
  end

  def attack
    current_turn.beginning_of_combat!
    current_turn.declare_attackers!
    p1.declare_attacker(attacker: caster, target: p2)
    current_turn.attackers_declared!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "casts a dream-counter card for free when it attacks" do
    bolt = exiled_bolt
    attack

    expect(game.choices.last).to be_a(Magic::Cards::ParsedDreamCaster::DreamCastChoice)
    game.resolve_choice!(target: bolt, targets: [p2])
    game.stack.resolve!

    expect(p2.life).to eq(17)
    expect(p1.mana_pool.values.sum).to eq(0)
    expect(bolt.zone).to be_graveyard
  end

  it "offers no choice when nothing is exiled with a dream counter" do
    attack

    expect(game.choices).to be_empty
  end
end

# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Effects::TapPlayerCreaturesStunPerEnergy do
  include_context "two player game"

  let(:text) do
    "Parsed Stun Ray {3}{W}\nSorcery\n" \
      "Tap all creatures target player controls. You may pay any amount of {E}. If you do, choose up to that many " \
      "creatures tapped this way. Put a stun counter on each of them.\n"
  end

  let(:ray) { Card("Parsed Stun Ray", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) }
  let!(:angel) { ResolvePermanent("Serra Angel", owner: p2) }
  let!(:mine) { ResolvePermanent("Grizzly Bears", owner: p1) }

  before do
    unless Magic::Cards.const_defined?(:ParsedStunRay)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
    p1.hand.items.clear
    p1.hand.add(ray)
  end

  def cast!(target = p2)
    p1.add_mana(white: 4)
    action = cast_action(player: p1, card: ray)
    action.pay_mana(generic: { white: 3 }, white: 1)
    action.targeting(target)
    game.take_action(action)
    game.stack.resolve!
    game.settle!
  end

  def stun_count(permanent) = permanent.counters.of_type(Magic::Counters::Stun).count

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "taps all creatures the target player controls, and none of yours" do
    cast!

    expect([bears, angel].map(&:tapped?)).to eq([true, true])
    expect(mine).not_to be_tapped
  end

  it "offers no energy payment when you have no energy" do
    cast!

    expect(game.choices).to be_empty
    expect(stun_count(bears)).to eq(0)
  end

  context "with energy" do
    before { p1.add_counter("energy", amount: 3) }

    it "pays that much energy and stuns up to that many creatures tapped this way" do
      cast!
      game.resolve_choice!(amount: 1)
      game.resolve_choice!(creatures: [angel])

      expect(p1.energy).to eq(2)
      expect(stun_count(angel)).to eq(1)
      expect(stun_count(bears)).to eq(0)
    end

    it "rejects choosing more creatures than energy paid" do
      cast!
      game.resolve_choice!(amount: 1)

      expect { game.resolve_choice!(creatures: [angel, bears]) }.to raise_error(ArgumentError, /at most 1/)
    end

    it "does nothing more when you pay nothing" do
      cast!
      game.skip_choice!

      expect(game.choices).to be_empty
      expect(p1.energy).to eq(3)
      expect(stun_count(angel)).to eq(0)
    end

    it "does not offer creatures that were already tapped" do
      bears.tap!
      cast!
      game.resolve_choice!(amount: 2)

      expect(game.choices.first.choices).to eq([angel])
    end
  end
end

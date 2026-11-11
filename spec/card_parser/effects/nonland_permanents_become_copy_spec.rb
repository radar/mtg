# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Each nonland permanent you control becomes a copy of target non-Aura permanent.\"" do
  include_context "two player game"

  let(:text) { "Parsed Mirror Shift {4}{U}{U}\nInstant\nEach nonland permanent you control becomes a copy of target non-Aura permanent.\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedMirrorShift)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let(:card) { Card("Parsed Mirror Shift", owner: p1) }
  let!(:wood_elves) { ResolvePermanent("Wood Elves", owner: p1) }
  let!(:sol_ring) { ResolvePermanent("Sol Ring", owner: p1) }
  let!(:forest) { ResolvePermanent("Forest", owner: p1) }
  let!(:setessan_training) { ResolvePermanent("Setessan Training", owner: p1) }
  let!(:opponent_bears) { ResolvePermanent("Grizzly Bears", owner: p2) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "can't target an Aura but can target any other permanent" do
    expect(card.target_choices).not_to include(setessan_training)
    expect(card.target_choices).to include(wood_elves, opponent_bears)
  end

  context "when it resolves" do
    before do
      p1.add_mana(blue: 6)
      p1.cast(card:) do
        _1.pay_mana(generic: { blue: 4 }, blue: 2)
        _1.targeting(opponent_bears)
      end
      game.stack.resolve!
      game.tick!
    end

    it "turns each nonland permanent you control into the target" do
      expect(wood_elves.name).to eq("Grizzly Bears")
      expect(sol_ring.name).to eq("Grizzly Bears")
    end

    it "leaves lands alone" do
      expect(forest.name).to eq("Forest")
    end
  end
end

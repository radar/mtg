# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::CardParser::Effects::RegenerateSelf do
  include_context "two player game"

  it "parses '{B}: Regenerate ~.' as a supported ability" do
    text = "Parsed Regen Bones {1}{B}\nCreature — Skeleton\n{B}: Regenerate ~.\n1/1\n"
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  describe "a generated creature" do
    before do
      unless Magic::Cards.const_defined?(:ParsedRegenBones)
        text = "Parsed Regen Bones {1}{B}\nCreature — Skeleton\n{B}: Regenerate ~.\n1/1\n"
        TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
      end
    end

    let!(:bones) { ResolvePermanent("Parsed Regen Bones", owner: p1) }

    it "gets a regeneration shield when activated" do
      p1.add_mana(black: 1)
      p1.activate_ability(ability: bones.activated_abilities.first) { |a| a.pay_mana(black: 1) }
      game.stack.resolve!
      game.settle!

      expect(bones.regeneration_shield?).to be(true)
    end
  end
end

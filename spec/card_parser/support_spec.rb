# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Support N" do
  include_context "two player game"

  before do
    unless Magic::Cards.const_defined?(:ParsedSupporter)
      text = "Parsed Supporter {2}{G}\nCreature — Elf\nWhen ~ enters, support 2.\n2/2\n"
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  it "puts a +1/+1 counter on another creature when it enters" do
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    ResolvePermanent("Parsed Supporter", owner: p1)
    game.settle!
    game.resolve_choice!(targets: [bears]) if game.choices.any?
    game.stack.resolve! until game.stack.empty?
    game.settle!

    expect(bears.power).to eq(3)
  end
end
